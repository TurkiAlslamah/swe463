import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/report.dart';
import 'supabase_service.dart';

/// An error whose message can be shown to the user as it is.
class ReportFailure implements Exception {
  const ReportFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Repository for reports: the Supabase `reports` table and the
/// `report-photos` bucket. Providers talk only to this class.
class ReportService {
  static const List<String> categories = [
    'Electronics',
    'Keys',
    'Cards & IDs',
    'Bags',
    'Bottles',
    'Wallets',
    'Other',
  ];

  static String buildingLabel(String buildingId) =>
      buildingId == 'library' ? 'Library' : 'Building $buildingId';

  SupabaseClient get _db {
    if (!SupabaseService.isConfigured) {
      throw const ReportFailure(SupabaseService.missingKeys);
    }
    return SupabaseService.client;
  }

  Future<List<Report>> fetchReports() async {
    final rows = await _db
        .from('reports')
        .select()
        .order('occurred_at', ascending: false);
    return rows.map(Report.fromMap).toList();
  }

  /// Uploads the photo (if any), saves the report and returns the stored
  /// copy, which carries the real id given by the database.
  Future<Report> addReport(Report report, {XFile? photo}) async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) {
      throw const ReportFailure('Your session ended. Sign in again.');
    }
    final photoUrl = photo == null ? null : await _uploadPhoto(uid, photo);
    final row = report.toMap()
      ..remove('id') // Postgres creates the id.
      ..['owner_id'] = uid
      ..['photo_url'] = photoUrl;
    final saved = await _db.from('reports').insert(row).select().single();
    return Report.fromMap(saved);
  }

  Future<void> updateStatus(String id, ReportStatus status) async {
    final rows = await _db
        .from('reports')
        .update({'status': status.name})
        .eq('id', id)
        .select();
    if (rows.isEmpty) {
      throw const ReportFailure('Only the owner can change this report.');
    }
  }

  /// Calls [onChange] whenever anyone posts a report or changes its status,
  /// so every screen stays up to date. Returns a function that stops it.
  VoidCallback listen(ValueChanged<Report> onChange) {
    final db = _db;
    final channel = db
        .channel('reports-feed')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'reports',
          callback: (payload) {
            if (payload.newRecord.isEmpty) return;
            onChange(Report.fromMap(payload.newRecord));
          },
        )
        .subscribe();
    return () => db.removeChannel(channel);
  }

  Future<String> _uploadPhoto(String uid, XFile photo) async {
    final bytes = await photo.readAsBytes();
    final isPng = photo.name.toLowerCase().endsWith('.png');
    final path =
        '$uid/${DateTime.now().millisecondsSinceEpoch}.${isPng ? 'png' : 'jpg'}';
    final bucket = _db.storage.from(SupabaseService.photoBucket);
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: isPng ? 'image/png' : 'image/jpeg'),
    );
    return bucket.getPublicUrl(path);
  }

  /// Turns any error into a short message for a SnackBar or error state.
  static String describe(Object error) {
    if (error is ReportFailure) return error.message;
    if (error is PostgrestException) return 'Server error: ${error.message}';
    if (error is StorageException) {
      return 'Photo upload failed: ${error.message}';
    }
    return 'No connection. Check your internet and try again.';
  }
}

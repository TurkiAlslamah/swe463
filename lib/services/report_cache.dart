import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/report.dart';

/// The last report list that came from Supabase, saved on the phone.
///
/// Home, Search, Saved Reports and the map read it when the server cannot
/// be reached, so the app still works offline (read only).
class ReportCache {
  static const String _key = 'reports_cache_v1';

  Future<void> save(List<Report> reports) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'saved_at': DateTime.now().toUtc().toIso8601String(),
        'reports': [for (final r in reports) r.toMap()],
      }),
    );
  }

  /// The saved copy, or null if there is none (or it cannot be read).
  Future<CachedReports?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return CachedReports(
        savedAt: DateTime.parse(json['saved_at'] as String).toLocal(),
        reports: [
          for (final row in json['reports'] as List)
            Report.fromMap(Map<String, dynamic>.from(row as Map)),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

class CachedReports {
  const CachedReports({required this.savedAt, required this.reports});

  final DateTime savedAt;
  final List<Report> reports;
}

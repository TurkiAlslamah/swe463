import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/match_notification.dart';
import 'report_service.dart';
import 'supabase_service.dart';

/// Smart-match alerts (F6): the Supabase `notifications` table. The rows
/// are written by the database trigger; the app reads them, marks them
/// read and listens for new ones.
class NotificationService {
  SupabaseClient get _db {
    if (!SupabaseService.isConfigured) {
      throw const ReportFailure(SupabaseService.missingKeys);
    }
    return SupabaseService.client;
  }

  /// The signed-in user's alerts, newest first (the read policy keeps
  /// everyone else's out).
  Future<List<MatchNotification>> fetch() async {
    final rows = await _db
        .from('notifications')
        .select()
        .order('created_at', ascending: false);
    return rows.map(MatchNotification.fromMap).toList();
  }

  Future<void> markRead(String id) async {
    await _db.from('notifications').update({'is_read': true}).eq('id', id);
  }

  Future<void> markAllRead() async {
    await _db
        .from('notifications')
        .update({'is_read': true}).eq('is_read', false);
  }

  /// Calls [onNew] when the trigger creates an alert for this user.
  /// Returns a function that stops listening.
  VoidCallback listen(ValueChanged<MatchNotification> onNew) {
    final db = _db;
    final channel = db
        .channel('match-alerts')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          callback: (payload) =>
              onNew(MatchNotification.fromMap(payload.newRecord)),
        )
        .subscribe();
    return () => db.removeChannel(channel);
  }
}

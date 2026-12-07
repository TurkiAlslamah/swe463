import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/conversation.dart';
import '../models/message.dart';
import 'supabase_service.dart';

/// A chat error whose message can be shown to the user as it is.
class ChatFailure implements Exception {
  const ChatFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Chat (F4): the Supabase `conversations` and `messages` tables, the
/// functions in supabase/schema.sql, and Realtime for new messages.
class ChatService {
  SupabaseClient get _db {
    if (!SupabaseService.isConfigured) {
      throw const ChatFailure(SupabaseService.missingKeys);
    }
    return SupabaseService.client;
  }

  /// The signed-in user's chats, newest message first.
  Future<List<Conversation>> fetchConversations() async {
    final rows = await _db
        .from('conversations')
        .select()
        .order('last_message_at', ascending: false);
    return rows.map(Conversation.fromMap).toList();
  }

  /// Unread messages per conversation id (chats with none are left out).
  Future<Map<String, int>> fetchUnreadCounts() async {
    final rows = await _db.rpc('unread_counts') as List;
    return {
      for (final row in rows.cast<Map<String, dynamic>>())
        row['conversation_id'] as String: row['unread'] as int,
    };
  }

  /// Display names for user ids, read from `profiles`.
  Future<Map<String, String>> fetchNames(Iterable<String> userIds) async {
    final ids = userIds.toSet().toList();
    if (ids.isEmpty) return {};
    final rows = await _db
        .from('profiles')
        .select('id, name, email')
        .inFilter('id', ids);
    return {
      for (final row in rows)
        row['id'] as String: displayName(
          row['name'] as String? ?? '',
          row['email'] as String? ?? '',
        ),
    };
  }

  Future<List<Message>> fetchMessages(String conversationId) async {
    final rows = await _db
        .from('messages')
        .select()
        .eq('conversation_id', conversationId)
        .order('sent_at');
    return rows.map(Message.fromMap).toList();
  }

  Future<Message> sendMessage(String conversationId, String text) async {
    final row = await _db
        .from('messages')
        .insert({'conversation_id': conversationId, 'text': text})
        .select()
        .single();
    return Message.fromMap(row);
  }

  /// Returns the chat about this report, creating it the first time.
  Future<Conversation> startConversation(String reportId) async {
    final row = await _db.rpc(
      'start_conversation',
      params: {'p_report_id': reportId},
    );
    return Conversation.fromMap(Map<String, dynamic>.from(row as Map));
  }

  Future<void> markRead(String conversationId) async {
    await _db.rpc(
      'mark_conversation_read',
      params: {'p_conversation_id': conversationId},
    );
  }

  /// Listens for new messages and chat updates. The read policies decide
  /// what arrives, so only the user's own chats do. Returns a stop function.
  VoidCallback listen({
    required ValueChanged<Message> onMessage,
    required ValueChanged<Conversation> onConversation,
  }) {
    final db = _db;
    final channel = db
        .channel('chat-feed')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          callback: (payload) => onMessage(Message.fromMap(payload.newRecord)),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'conversations',
          callback: (payload) {
            if (payload.newRecord.isEmpty) return;
            onConversation(Conversation.fromMap(payload.newRecord));
          },
        )
        .subscribe();
    return () => db.removeChannel(channel);
  }

  /// "Sara Ahmed" -> "Sara A."; an empty name falls back to the email.
  static String displayName(String name, String email) {
    final parts = name.trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    if (parts.isEmpty) return email.split('@').first;
    if (parts.length == 1) return parts.first;
    return '${parts.first} ${parts.last[0].toUpperCase()}.';
  }

  /// Turns any error into a short message for a SnackBar or error state.
  static String describe(Object error) {
    if (error is ChatFailure) return error.message;
    if (error is PostgrestException) {
      // Messages raised in supabase/schema.sql, e.g. "This is your own report".
      if (error.code == 'P0001') return error.message;
      return 'Server error: ${error.message}';
    }
    return 'No connection. Check your internet and try again.';
  }
}

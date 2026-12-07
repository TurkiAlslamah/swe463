/// One chat about one report (Supabase `conversations` table).
/// [userA] started the chat; [userB] owns the report.
class Conversation {
  final String id;
  final String reportId;
  final String userA;
  final String userB;
  final String lastMessage;
  final DateTime lastMessageAt;

  const Conversation({
    required this.id,
    required this.reportId,
    required this.userA,
    required this.userB,
    this.lastMessage = '',
    required this.lastMessageAt,
  });

  /// The other person in the chat.
  String otherUser(String me) => me == userA ? userB : userA;

  Conversation copyWith({String? lastMessage, DateTime? lastMessageAt}) {
    return Conversation(
      id: id,
      reportId: reportId,
      userA: userA,
      userB: userB,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
    );
  }

  factory Conversation.fromMap(Map<String, dynamic> map) {
    return Conversation(
      id: map['id'] as String,
      reportId: map['report_id'] as String,
      userA: map['user_a'] as String,
      userB: map['user_b'] as String,
      lastMessage: (map['last_message'] ?? '') as String,
      lastMessageAt: DateTime.parse(map['last_message_at'] as String).toLocal(),
    );
  }
}

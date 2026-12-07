/// A smart-match alert (F6): someone found an item that looks like one
/// the user lost. Rows are created by the trigger in supabase/schema.sql.
class MatchNotification {
  final String id;
  final String userId;
  final String lostReportId;
  final String foundReportId;
  final bool isRead;
  final DateTime createdAt;

  const MatchNotification({
    required this.id,
    required this.userId,
    required this.lostReportId,
    required this.foundReportId,
    required this.isRead,
    required this.createdAt,
  });

  MatchNotification copyWith({bool? isRead}) {
    return MatchNotification(
      id: id,
      userId: userId,
      lostReportId: lostReportId,
      foundReportId: foundReportId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }

  factory MatchNotification.fromMap(Map<String, dynamic> map) {
    return MatchNotification(
      id: map['id'] as String,
      userId: map['user_id'] as String,
      lostReportId: map['lost_report_id'] as String,
      foundReportId: map['found_report_id'] as String,
      isRead: map['is_read'] as bool,
      createdAt: DateTime.parse(map['created_at'] as String).toLocal(),
    );
  }
}

// In-memory stand-ins for the Supabase services, used only by the tests.
// The app itself always talks to Supabase (see lib/services).
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laqait/models/app_user.dart';
import 'package:laqait/models/conversation.dart';
import 'package:laqait/models/match_notification.dart';
import 'package:laqait/models/message.dart';
import 'package:laqait/models/report.dart';
import 'package:laqait/services/auth_service.dart';
import 'package:laqait/services/chat_service.dart';
import 'package:laqait/services/notification_service.dart';
import 'package:laqait/services/report_service.dart';

const String me = 'u1';

/// Accepts any @kfupm.edu.sa email; the password "wrong" fails.
class FakeAuthService implements AuthService {
  AppUser? _user;

  @override
  AppUser? get currentUser => _user;

  @override
  Stream<AppUser?> get changes => const Stream<AppUser?>.empty();

  @override
  Future<AppUser> signIn(String email, String password) async {
    if (password == 'wrong') throw const AuthFailure('Wrong email or password');
    return _user = AppUser(id: me, name: 'Omar Alqahtani', email: email.trim());
  }

  @override
  Future<AppUser> signUp(String name, String email, String password) async {
    return _user = AppUser(id: me, name: name.trim(), email: email.trim());
  }

  @override
  Future<void> signOut() async => _user = null;
}

/// Keeps reports in a list. Set [offline] to make every call fail like a
/// phone with no connection; call [push] to act like a Realtime update.
class FakeReportService implements ReportService {
  FakeReportService({List<Report>? reports})
      : _reports = reports ?? sampleReports();

  final List<Report> _reports;
  bool offline = false;
  ValueChanged<Report>? _listener;
  int _nextId = 100;

  static const ReportFailure _noConnection =
      ReportFailure('No connection. Check your internet and try again.');

  @override
  Future<List<Report>> fetchReports() async {
    if (offline) throw _noConnection;
    return List.of(_reports)
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  }

  @override
  Future<Report> addReport(Report report, {XFile? photo}) async {
    if (offline) throw _noConnection;
    final saved = report.copyWith(id: 'r${_nextId++}', photoUrl: photo?.path);
    _reports.insert(0, saved);
    return saved;
  }

  @override
  Future<void> updateStatus(String id, ReportStatus status) async {
    if (offline) throw _noConnection;
    final i = _reports.indexWhere((r) => r.id == id);
    if (i != -1) _reports[i] = _reports[i].copyWith(status: status);
  }

  @override
  VoidCallback listen(ValueChanged<Report> onChange) {
    _listener = onChange;
    return () => _listener = null;
  }

  bool get isListening => _listener != null;

  /// Another phone posted or changed [report].
  void push(Report report) {
    final i = _reports.indexWhere((r) => r.id == report.id);
    if (i == -1) {
      _reports.add(report);
    } else {
      _reports[i] = report;
    }
    _listener?.call(report);
  }
}

/// Chats kept in memory for [userId]. Call [receive] to act like the other
/// person sending a message through Realtime.
class FakeChatService implements ChatService {
  FakeChatService({this.userId = me, Map<String, String>? reportOwners})
      : reportOwners =
            reportOwners ?? {for (final r in sampleReports()) r.id: r.ownerId};

  final String userId;
  final Map<String, String> reportOwners;
  final List<Conversation> conversations = [];
  final Map<String, List<Message>> messages = {};
  final Map<String, String> names = {'u2': 'Sara A.', 'u3': 'Mohammed K.'};
  final Map<String, int> unread = {};
  final List<String> markedRead = [];
  bool offline = false;
  ValueChanged<Message>? _onMessage;
  int _nextId = 1;

  static const ChatFailure _noConnection =
      ChatFailure('No connection. Check your internet and try again.');

  bool get isListening => _onMessage != null;

  @override
  Future<List<Conversation>> fetchConversations() async {
    if (offline) throw _noConnection;
    return List.of(conversations)
      ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
  }

  @override
  Future<Map<String, int>> fetchUnreadCounts() async {
    if (offline) throw _noConnection;
    return Map.of(unread);
  }

  @override
  Future<Map<String, String>> fetchNames(Iterable<String> userIds) async => {
        for (final id in userIds)
          if (names.containsKey(id)) id: names[id]!,
      };

  @override
  Future<List<Message>> fetchMessages(String conversationId) async {
    if (offline) throw _noConnection;
    return List.of(messages[conversationId] ?? const <Message>[]);
  }

  @override
  Future<Message> sendMessage(String conversationId, String text) async {
    if (offline) throw _noConnection;
    final m = Message(
      id: 'm${_nextId++}',
      conversationId: conversationId,
      senderId: userId,
      text: text,
      sentAt: DateTime.now(),
    );
    messages.putIfAbsent(conversationId, () => []).add(m);
    return m;
  }

  @override
  Future<Conversation> startConversation(String reportId) async {
    if (offline) throw _noConnection;
    final owner = reportOwners[reportId];
    if (owner == null) throw const ChatFailure('Report not found');
    if (owner == userId) throw const ChatFailure('This is your own report');
    for (final c in conversations) {
      if (c.reportId == reportId && c.userA == userId) return c;
    }
    final c = Conversation(
      id: 'c${_nextId++}',
      reportId: reportId,
      userA: userId,
      userB: owner,
      lastMessageAt: DateTime.now(),
    );
    conversations.add(c);
    return c;
  }

  @override
  Future<void> markRead(String conversationId) async =>
      markedRead.add(conversationId);

  @override
  VoidCallback listen({
    required ValueChanged<Message> onMessage,
    required ValueChanged<Conversation> onConversation,
  }) {
    _onMessage = onMessage;
    return () => _onMessage = null;
  }

  /// The other person sent [text] in [conversationId].
  Message receive(String conversationId, String text, {String from = 'u2'}) {
    final m = Message(
      id: 'm${_nextId++}',
      conversationId: conversationId,
      senderId: from,
      text: text,
      sentAt: DateTime.now(),
    );
    messages.putIfAbsent(conversationId, () => []).add(m);
    _onMessage?.call(m);
    return m;
  }
}

/// Alerts kept in memory. Call [arrive] to act like the match trigger
/// creating an alert while the app is open.
class FakeNotificationService implements NotificationService {
  FakeNotificationService({List<MatchNotification>? items})
      : items = items ?? [];

  final List<MatchNotification> items;
  bool offline = false;
  ValueChanged<MatchNotification>? _onNew;

  static const ReportFailure _noConnection =
      ReportFailure('No connection. Check your internet and try again.');

  bool get isListening => _onNew != null;

  @override
  Future<List<MatchNotification>> fetch() async {
    if (offline) throw _noConnection;
    return List.of(items);
  }

  @override
  Future<void> markRead(String id) async {
    if (offline) throw _noConnection;
    for (var i = 0; i < items.length; i++) {
      if (items[i].id == id) items[i] = items[i].copyWith(isRead: true);
    }
  }

  @override
  Future<void> markAllRead() async {
    if (offline) throw _noConnection;
    for (var i = 0; i < items.length; i++) {
      items[i] = items[i].copyWith(isRead: true);
    }
  }

  @override
  VoidCallback listen(ValueChanged<MatchNotification> onNew) {
    _onNew = onNew;
    return () => _onNew = null;
  }

  void arrive(MatchNotification n) {
    items.insert(0, n);
    _onNew?.call(n);
  }
}

MatchNotification matchAlert(String id,
        {String lost = 'r8', String found = 'r6', bool read = false}) =>
    MatchNotification(
      id: id,
      userId: me,
      lostReportId: lost,
      foundReportId: found,
      isRead: read,
      createdAt: DateTime.now(),
    );

/// The reports from the Figma frames, as test data.
List<Report> sampleReports() {
  final now = DateTime.now();
  Report r(String id, ReportType type, String title, String desc, String cat,
      String building, int daysAgo, String owner,
      [ReportStatus status = ReportStatus.active]) {
    return Report(
      id: id,
      type: type,
      title: title,
      description: desc,
      category: cat,
      buildingId: building,
      occurredAt: now.subtract(Duration(days: daysAgo)),
      status: status,
      ownerId: owner,
    );
  }

  const f = ReportType.found;
  const l = ReportType.lost;
  return [
    r('r1', f, 'Black AirPods case', 'Found on a desk in room 120.',
        'Electronics', '22', 0, 'u2'),
    r('r2', f, 'Student ID card', 'Left at the front desk.', 'Cards & IDs',
        'library', 1, 'u3'),
    r('r3', f, 'Car keys with blue tag', 'Found near the parking gate.', 'Keys',
        '59', 2, 'u4'),
    r('r4', f, 'Blue water bottle', 'Found in the cafeteria.', 'Bottles', '24',
        3, me, ReportStatus.recovered),
    r('r5', f, 'Black wallet', 'Found in the prayer room.', 'Wallets', '4', 4,
        'u2'),
    r('r6', f, 'Casio calculator', 'Found after the exam in room 101.',
        'Electronics', '6', 0, 'u3'),
    r('r7', l, 'Gray backpack', 'Gray backpack with a laptop inside.', 'Bags',
        '76', 0, me),
    r('r8', l, 'Casio calculator', 'fx-991 with my name on the back.',
        'Electronics', '6', 1, me),
    r('r9', l, 'House keys', 'Three keys on a red ring.', 'Keys', '22', 5,
        'u4'),
  ];
}

// In-memory stand-ins for the Supabase services, used only by the tests.
// The app itself always talks to Supabase (see lib/services).
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laqait/models/app_user.dart';
import 'package:laqait/models/report.dart';
import 'package:laqait/services/auth_service.dart';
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

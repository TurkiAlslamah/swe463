import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/match_notification.dart';
import '../services/notification_service.dart';
import '../services/report_service.dart';

/// Smart-match alerts (F6) and the unread count on the Home bell.
class NotificationsProvider extends ChangeNotifier {
  NotificationsProvider({NotificationService? service})
      : _service = service ?? NotificationService();

  final NotificationService _service;
  final StreamController<MatchNotification> _arrivals =
      StreamController<MatchNotification>.broadcast();

  List<MatchNotification> items = [];
  bool isLoading = false;
  String? error;
  String? _userId;
  VoidCallback? _stopListening;

  int get unreadCount => items.where((n) => !n.isRead).length;

  /// Alerts that arrive while the app is open (main.dart shows a SnackBar).
  Stream<MatchNotification> get arrivals => _arrivals.stream;

  /// Called by main.dart whenever the signed-in user changes.
  void setUser(String? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _stopListening?.call();
    _stopListening = null;
    items = [];
    error = null;
    notifyListeners();
    if (userId == null) return;
    load();
    try {
      _stopListening = _service.listen(_onNew);
    } catch (_) {
      // No live alerts; they still load when the screen is opened.
    }
  }

  Future<void> load() async {
    if (_userId == null) return;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      items = await _service.fetch();
    } catch (e) {
      error = ReportService.describe(e);
    }
    isLoading = false;
    notifyListeners();
  }

  /// Marks one alert read at once; it goes back to unread if saving fails.
  Future<void> markRead(String id) async {
    final before = items;
    if (!before.any((n) => n.id == id && !n.isRead)) return;
    items = [
      for (final n in items) n.id == id ? n.copyWith(isRead: true) : n,
    ];
    notifyListeners();
    try {
      await _service.markRead(id);
    } catch (_) {
      items = before;
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    if (unreadCount == 0) return;
    final before = items;
    items = [for (final n in items) n.copyWith(isRead: true)];
    notifyListeners();
    try {
      await _service.markAllRead();
    } catch (_) {
      items = before;
      notifyListeners();
      rethrow;
    }
  }

  void _onNew(MatchNotification n) {
    if (items.any((x) => x.id == n.id)) return;
    items = [n, ...items];
    notifyListeners();
    _arrivals.add(n);
  }

  @override
  void dispose() {
    _stopListening?.call();
    _arrivals.close();
    super.dispose();
  }
}

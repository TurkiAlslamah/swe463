import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'app_router.dart';
import 'models/match_notification.dart';
import 'providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/reports_provider.dart';
import 'providers/saved_provider.dart';
import 'services/auth_service.dart';
import 'services/chat_service.dart';
import 'services/notification_service.dart';
import 'services/report_service.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Keys come from --dart-define-from-file=env.json (see README).
  await SupabaseService.init();
  runApp(const LaqaitApp());
}

/// The services are created here; tests pass in-memory fakes instead.
class LaqaitApp extends StatefulWidget {
  const LaqaitApp({
    super.key,
    this.authService,
    this.reportService,
    this.chatService,
    this.notificationService,
  });

  final AuthService? authService;
  final ReportService? reportService;
  final ChatService? chatService;
  final NotificationService? notificationService;

  @override
  State<LaqaitApp> createState() => _LaqaitAppState();
}

class _LaqaitAppState extends State<LaqaitApp> {
  late final AuthProvider _auth = AuthProvider(service: widget.authService);
  late final ReportsProvider _reports =
      ReportsProvider(service: widget.reportService);
  late final ChatProvider _chat = ChatProvider(service: widget.chatService);
  late final NotificationsProvider _notes =
      NotificationsProvider(service: widget.notificationService);
  late final SavedProvider _saved = SavedProvider();
  late final StreamSubscription<MatchNotification> _alerts;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final GoRouter _router = createRouter(_auth);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    _onAuthChanged();
    _alerts = _notes.arrivals.listen(_showAlert);
    // Catch up on anything missed while the app was in the background.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (!_auth.isSignedIn) return;
      _reports.loadReports();
      _chat.loadConversations();
      _notes.load();
    });
  }

  /// Loads each user's data after sign-in and clears it on sign-out.
  void _onAuthChanged() {
    final userId = _auth.user?.id;
    _reports.setUser(userId);
    _chat.setUser(userId);
    _notes.setUser(userId);
    _saved.setUser(userId);
  }

  /// A smart match arrived while the app is open (F6).
  void _showAlert(MatchNotification n) {
    final lost = _reports.byId(n.lostReportId);
    _messenger.currentState?.showSnackBar(SnackBar(
      content: Text(lost == null
          ? 'Possible match for an item you lost'
          : 'Possible match for your ${lost.title}'),
      persist: false,
      action: SnackBarAction(
        label: 'View',
        onPressed: () => _router.push('/notifications'),
      ),
    ));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _alerts.cancel();
    _auth.removeListener(_onAuthChanged);
    _router.dispose();
    _reports.dispose();
    _chat.dispose();
    _notes.dispose();
    _saved.dispose();
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _auth),
        ChangeNotifierProvider<ReportsProvider>.value(value: _reports),
        ChangeNotifierProvider<ChatProvider>.value(value: _chat),
        ChangeNotifierProvider<NotificationsProvider>.value(value: _notes),
        ChangeNotifierProvider<SavedProvider>.value(value: _saved),
      ],
      child: MaterialApp.router(
        title: 'Laqait',
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _messenger,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        routerConfig: _router,
      ),
    );
  }
}

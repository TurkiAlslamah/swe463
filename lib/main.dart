import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'app_router.dart';
import 'providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/notifications_provider.dart';
import 'providers/reports_provider.dart';
import 'providers/saved_provider.dart';
import 'services/auth_service.dart';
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
  const LaqaitApp({super.key, this.authService, this.reportService});

  final AuthService? authService;
  final ReportService? reportService;

  @override
  State<LaqaitApp> createState() => _LaqaitAppState();
}

class _LaqaitAppState extends State<LaqaitApp> {
  late final AuthProvider _auth = AuthProvider(service: widget.authService);
  late final ReportsProvider _reports =
      ReportsProvider(service: widget.reportService);
  late final GoRouter _router = createRouter(_auth);
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    _onAuthChanged();
    // Catch up on anything missed while the app was in the background.
    _lifecycle = AppLifecycleListener(onResume: () {
      if (_auth.isSignedIn) _reports.loadReports();
    });
  }

  /// Loads each user's data after sign-in and clears it on sign-out.
  void _onAuthChanged() => _reports.setUser(_auth.user?.id);

  @override
  void dispose() {
    _lifecycle.dispose();
    _auth.removeListener(_onAuthChanged);
    _router.dispose();
    _reports.dispose();
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _auth),
        ChangeNotifierProvider<ReportsProvider>.value(value: _reports),
        ChangeNotifierProvider(
            create: (_) => ChatProvider()..loadConversations()),
        ChangeNotifierProvider(create: (_) => NotificationsProvider()..load()),
        ChangeNotifierProvider(create: (_) => SavedProvider()..load()),
      ],
      child: MaterialApp.router(
        title: 'Laqait',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        routerConfig: _router,
      ),
    );
  }
}

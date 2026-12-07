import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'screens/account_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/chats_screen.dart';
import 'screens/home_screen.dart';
import 'screens/map_picker_screen.dart';
import 'screens/map_view_screen.dart';
import 'screens/new_report_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/report_details_screen.dart';
import 'screens/saved_reports_screen.dart';
import 'screens/search_screen.dart';
import 'screens/sign_in_screen.dart';
import 'screens/sign_up_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/app_colors.dart';

/// Routes follow the navigation flow in Section 3 of the Phase 2 document.
GoRouter createRouter(AuthProvider auth) {
  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: auth,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      // Splash decides by itself where to go next.
      if (loc == '/splash') return null;
      final isPublic =
          loc == '/onboarding' || loc == '/sign-in' || loc == '/sign-up';
      if (!auth.isSignedIn && !isPublic) return '/sign-in';
      if (auth.isSignedIn && isPublic) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
      GoRoute(
        path: '/onboarding',
        builder: (_, __) => const OnboardingScreen(),
      ),
      GoRoute(path: '/sign-in', builder: (_, __) => const SignInScreen()),
      GoRoute(path: '/sign-up', builder: (_, __) => const SignUpScreen()),

      // Bottom navigation: Home, Search, Report, Chats, Account.
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/search', builder: (_, __) => const SearchScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/report', builder: (_, __) => const NewReportScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/chats', builder: (_, __) => const ChatsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
                path: '/account', builder: (_, __) => const AccountScreen()),
          ]),
        ],
      ),

      // Full-screen pages opened on top of the tabs.
      GoRoute(
        path: '/notifications',
        builder: (_, __) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/map',
        builder: (_, state) => MapViewScreen(
          focusBuildingId: state.uri.queryParameters['building'],
        ),
      ),
      GoRoute(
        path: '/map-picker',
        builder: (_, __) => const MapPickerScreen(),
      ),
      GoRoute(
        path: '/reports/:id',
        builder: (_, state) =>
            ReportDetailsScreen(reportId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/saved',
        builder: (_, __) => const SavedReportsScreen(),
      ),
      GoRoute(
        path: '/chats/:id',
        builder: (_, state) =>
            ChatScreen(conversationId: state.pathParameters['id']!),
      ),
    ],
  );
}

class MainShell extends StatelessWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final unreadChats = context.watch<ChatProvider>().totalUnread;
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: Icon(Icons.search),
            label: 'Search',
          ),
          const NavigationDestination(
            icon: _ReportButton(),
            label: 'Report',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unreadChats > 0,
              label: Text('$unreadChats'),
              child: const Icon(Icons.chat_bubble_outline),
            ),
            selectedIcon: Badge(
              isLabelVisible: unreadChats > 0,
              label: Text('$unreadChats'),
              child: const Icon(Icons.chat_bubble),
            ),
            label: 'Chats',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Account',
          ),
        ],
      ),
    );
  }
}

/// The middle tab: a clay circle with a plus, so posting stands out.
class _ReportButton extends StatelessWidget {
  const _ReportButton();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    // Takes an icon's 24 px in the layout (so the label lines up with the
    // other tabs) but paints a bigger circle.
    return SizedBox.square(
      dimension: 24,
      child: OverflowBox(
        alignment: Alignment.bottomCenter,
        maxWidth: 46,
        maxHeight: 46,
        child: _circle(colors),
      ),
    );
  }

  Widget _circle(AppColors colors) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: colors.brand,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: colors.brand.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Icon(Icons.add, color: colors.onBrand, size: 26),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:laqait/main.dart';
import 'package:laqait/providers/saved_provider.dart';
import 'package:laqait/screens/saved_reports_screen.dart';
import 'package:laqait/screens/search_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Phone storage that cannot be opened (like a full or broken disk).
Future<SharedPreferences> _brokenStorage() =>
    Future<SharedPreferences>.error(Exception('disk full'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SavedProvider', () {
    test('load reads the IDs saved on the phone', () async {
      SharedPreferences.setMockInitialValues({
        'saved_report_ids': ['r1', 'r3'],
      });
      final saved = SavedProvider();
      expect(saved.isLoaded, isFalse);

      await saved.load();
      expect(saved.isLoaded, isTrue);
      expect(saved.error, isNull);
      expect(saved.ids, {'r1', 'r3'});
      expect(saved.isSaved('r1'), isTrue);
      expect(saved.isSaved('r2'), isFalse);
    });

    test('toggle writes the list to the phone', () async {
      SharedPreferences.setMockInitialValues({});
      final saved = SavedProvider();
      await saved.load();

      await saved.toggle('r2');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('saved_report_ids'), ['r2']);
    });

    test('toggle twice removes the ID again', () async {
      SharedPreferences.setMockInitialValues({
        'saved_report_ids': ['r1'],
      });
      final saved = SavedProvider();
      await saved.load();

      await saved.toggle('r2');
      await saved.toggle('r2');
      expect(saved.ids, {'r1'});
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('saved_report_ids'), ['r1']);
    });

    test('a broken saved list gives an error instead of a crash', () async {
      SharedPreferences.setMockInitialValues({
        'saved_report_ids': 'not a list',
      });
      final saved = SavedProvider();
      await saved.load();
      expect(saved.isLoaded, isTrue);
      expect(saved.ids, isEmpty);
      expect(saved.error, isNotNull);
    });

    test('a save that fails is undone and reported', () async {
      final saved = SavedProvider(storage: _brokenStorage);
      var updates = 0;
      saved.addListener(() => updates++);

      await saved.toggle('r1');
      expect(saved.isSaved('r1'), isFalse);
      expect(saved.error, contains('Could not save'));
      expect(updates, 2); // shown at once, then undone
    });

    test('a removal that fails puts the ID back', () async {
      SharedPreferences.setMockInitialValues({
        'saved_report_ids': ['r1'],
      });
      var broken = false;
      final saved = SavedProvider(
        storage: () =>
            broken ? _brokenStorage() : SharedPreferences.getInstance(),
      );
      await saved.load();

      broken = true;
      await saved.toggle('r1');
      expect(saved.isSaved('r1'), isTrue);
      expect(saved.error, contains('Could not remove'));

      // The next change that works clears the error.
      broken = false;
      await saved.toggle('r1');
      expect(saved.isSaved('r1'), isFalse);
      expect(saved.error, isNull);
    });

    test('each account on the phone has its own list', () async {
      SharedPreferences.setMockInitialValues({});
      final saved = SavedProvider();
      await saved.setUser('u1');
      await saved.toggle('r1');

      // Sign out: nothing is shown.
      await saved.setUser(null);
      expect(saved.ids, isEmpty);

      // The next person on the same phone starts with an empty list.
      await saved.setUser('u2');
      expect(saved.isLoaded, isTrue);
      expect(saved.ids, isEmpty);
      await saved.toggle('r2');

      // The first account gets its own list back.
      await saved.setUser('u1');
      expect(saved.ids, {'r1'});
    });

    test('the old list of the whole phone goes to the first account only',
        () async {
      SharedPreferences.setMockInitialValues({
        'saved_report_ids': ['r1'],
      });
      final saved = SavedProvider();
      await saved.setUser('u1');
      expect(saved.ids, {'r1'});

      await saved.setUser('u2');
      expect(saved.ids, isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('saved_report_ids'), isFalse);
    });
  });

  group('Saved Reports screen', () {
    /// Starts the app with fakes, signs in and opens /saved.
    Future<FakeReportService> openSaved(
      WidgetTester tester,
      Object savedIds, {
      bool offline = false,
    }) async {
      SharedPreferences.setMockInitialValues({
        'onboarding_done': true,
        'saved_report_ids': savedIds,
      });
      final service = FakeReportService()..offline = offline;
      await tester.pumpWidget(LaqaitApp(
        authService: FakeAuthService(),
        reportService: service,
        chatService: FakeChatService(),
        notificationService: FakeNotificationService(),
      ));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byType(TextFormField).at(0), 'omar@kfupm.edu.sa');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret1');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();

      GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/saved');
      await tester.pumpAndSettle();
      return service;
    }

    testWidgets('lists the saved reports', (tester) async {
      await openSaved(tester, ['r1', 'r3']);

      expect(find.text('2 saved reports'), findsOneWidget);
      expect(find.text('Black AirPods case'), findsOneWidget);
      expect(find.text('Car keys with blue tag'), findsOneWidget);
    });

    testWidgets('remove shows Undo, and Undo brings the report back',
        (tester) async {
      await openSaved(tester, ['r1']);

      await tester.tap(find.byTooltip('Remove from saved'));
      await tester.pumpAndSettle();
      expect(find.text('Black AirPods case'), findsNothing);
      expect(
          find.text('Removed "Black AirPods case" from saved'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Black AirPods case'), findsOneWidget);
    });

    testWidgets('a report that no longer exists can be removed',
        (tester) async {
      await openSaved(tester, ['r1', 'gone1']);

      expect(find.text('This report is no longer available'), findsOneWidget);
      await tester.tap(find.text('Remove'));
      await tester.pumpAndSettle();
      expect(find.text('This report is no longer available'), findsNothing);
      expect(find.text('Black AirPods case'), findsOneWidget);
    });

    testWidgets('a failed refresh shows the copy saved on the phone',
        (tester) async {
      final service = await openSaved(tester, ['r1']);

      service.offline = true;
      await tester.fling(
        find.descendant(
          of: find.byType(SavedReportsScreen),
          matching: find.byType(ListView),
        ),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();

      expect(find.text("Couldn't refresh your saved reports"), findsOneWidget);
      expect(find.textContaining('Offline copy from'), findsOneWidget);
      expect(find.text('Black AirPods case'), findsOneWidget);
      expect(find.textContaining('Still could not reach'), findsOneWidget);
    });

    testWidgets('nothing loaded: full error, and Try again recovers',
        (tester) async {
      final service = await openSaved(tester, ['r1'], offline: true);

      expect(find.text("We couldn't load your saved reports"), findsOneWidget);
      expect(find.text('Black AirPods case'), findsNothing);

      service.offline = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Black AirPods case'), findsOneWidget);
    });

    testWidgets('a broken saved list shows an error with Try again',
        (tester) async {
      await openSaved(tester, 'not a list');

      expect(find.text("We couldn't open your saved list"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('nothing saved: empty state opens Search', (tester) async {
      await openSaved(tester, <String>[]);

      expect(find.text('Nothing saved yet'), findsOneWidget);
      await tester.tap(find.text('Browse reports'));
      await tester.pumpAndSettle();
      expect(find.byType(SearchScreen), findsOneWidget);
    });
  });
}

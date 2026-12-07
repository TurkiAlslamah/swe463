import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:laqait/main.dart';
import 'package:laqait/screens/new_report_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

Future<void> openNewReport(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({'onboarding_done': true});
  await tester.pumpWidget(LaqaitApp(
    authService: FakeAuthService(),
    reportService: FakeReportService(),
    chatService: FakeChatService(),
    notificationService: FakeNotificationService(),
  ));
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).at(0), 'omar@kfupm.edu.sa');
  await tester.enterText(find.byType(TextFormField).at(1), 'secret1');
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.pumpAndSettle();
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/report');
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('posting an empty form marks every missing field',
      (tester) async {
    await openNewReport(tester);
    await tester.tap(find.text('Post report'));
    await tester.pumpAndSettle();

    expect(find.text('Enter the item name'), findsOneWidget);
    expect(find.text('Pick a category'), findsOneWidget);
    expect(find.text('Pick a building'), findsOneWidget);
    expect(
        find.text('Found items need a photo so the owner can recognise them'),
        findsOneWidget);
  });

  testWidgets('a lost report does not need a photo', (tester) async {
    await openNewReport(tester);
    await tester.tap(find.text('I lost something'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Post report'));
    await tester.pumpAndSettle();

    expect(find.text('Add a photo (optional)'), findsOneWidget);
    expect(find.textContaining('need a photo'), findsNothing);
    expect(find.text('Enter the item name'), findsOneWidget);
  });

  testWidgets('short item names are rejected', (tester) async {
    await openNewReport(tester);
    await tester.enterText(find.byType(TextFormField).first, 'ab');
    await tester.tap(find.text('Post report'));
    await tester.pumpAndSettle();

    expect(find.text('Use at least 3 characters'), findsOneWidget);
  });

  testWidgets('the photo sheet offers camera and gallery', (tester) async {
    await openNewReport(tester);
    await tester.tap(find.text('Add a photo'));
    await tester.pumpAndSettle();

    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('From gallery'), findsOneWidget);
  });

  test('blocked camera and photos explain how to fix it', () {
    expect(NewReportScreen.accessDeniedMessage(ImageSource.camera),
        contains('camera access'));
    expect(NewReportScreen.accessDeniedMessage(ImageSource.gallery),
        contains('photo access'));
  });
}

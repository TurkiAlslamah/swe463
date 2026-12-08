import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/main.dart';
import 'package:laqait/models/app_user.dart';
import 'package:laqait/providers/auth_provider.dart';
import 'package:laqait/screens/sign_up_screen.dart';
import 'package:laqait/services/auth_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

/// Acts like Supabase when the email already has an account.
class _EmailTakenAuthService extends FakeAuthService {
  @override
  Future<AppUser> signUp(String name, String email, String password) async {
    throw const AuthFailure(
        'This email already has an account. Sign in instead.');
  }
}

void main() {
  // Onboarding was already seen, so the splash opens Sign In.
  setUp(
      () => SharedPreferences.setMockInitialValues({'onboarding_done': true}));

  /// Starts the app with fakes and opens Sign Up from Sign In.
  Future<void> openSignUp(WidgetTester tester, {AuthService? auth}) async {
    await tester.pumpWidget(LaqaitApp(
      authService: auth ?? FakeAuthService(),
      reportService: FakeReportService(),
      chatService: FakeChatService(),
      notificationService: FakeNotificationService(),
    ));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    // The test screen is small (800x600): scroll to the button first.
    final createAccount = find.widgetWithText(OutlinedButton, 'Create account');
    await tester.ensureVisible(createAccount);
    await tester.pumpAndSettle();
    await tester.tap(createAccount);
    await tester.pumpAndSettle();
    expect(find.byType(SignUpScreen), findsOneWidget);
  }

  /// Name, email, password, confirm password (in this order on screen).
  Future<void> fillForm(WidgetTester tester, List<String> values) async {
    for (var i = 0; i < values.length; i++) {
      await tester.enterText(find.byType(TextFormField).at(i), values[i]);
    }
  }

  Future<void> tapCreate(WidgetTester tester) async {
    final button = find.widgetWithText(FilledButton, 'Create account');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('Empty form shows an error under every field', (tester) async {
    await openSignUp(tester);

    await tapCreate(tester);

    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Enter your email'), findsOneWidget);
    expect(find.text('Enter a password'), findsOneWidget);
    expect(find.text('Repeat your password'), findsOneWidget);
    expect(find.byType(SignUpScreen), findsOneWidget);
  });

  testWidgets('Different passwords are rejected', (tester) async {
    await openSignUp(tester);

    await fillForm(
        tester, ['Naif Alenizi', 'naif@kfupm.edu.sa', 'secret1', 'secret2']);
    await tapCreate(tester);

    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(find.byType(SignUpScreen), findsOneWidget);
  });

  testWidgets('Valid form signs up and leaves Sign Up', (tester) async {
    await openSignUp(tester);

    await fillForm(
        tester, ['Naif Alenizi', 'naif@kfupm.edu.sa', 'secret1', 'secret1']);
    await tapCreate(tester);

    // The router opens Home once the user is signed in.
    expect(find.byType(SignUpScreen), findsNothing);
    final context = tester.element(find.byType(Scaffold).first);
    final user = context.read<AuthProvider>().user;
    expect(user?.name, 'Naif Alenizi');
    expect(user?.email, 'naif@kfupm.edu.sa');
  });

  testWidgets('A server error shows above the button', (tester) async {
    await openSignUp(tester, auth: _EmailTakenAuthService());

    await fillForm(
        tester, ['Naif Alenizi', 'naif@kfupm.edu.sa', 'secret1', 'secret1']);
    await tapCreate(tester);

    expect(find.text('This email already has an account. Sign in instead.'),
        findsOneWidget);
    expect(find.byType(SignUpScreen), findsOneWidget);
  });
}

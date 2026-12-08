import 'package:flutter_test/flutter_test.dart';
import 'package:laqait/providers/auth_provider.dart';
import 'package:laqait/utils/validators.dart';

void main() {
  group('Validators.kfupmEmail', () {
    test('rejects an empty email', () {
      expect(Validators.kfupmEmail(''), 'Enter your email');
      expect(Validators.kfupmEmail(null), 'Enter your email');
    });

    test('treats only spaces as empty', () {
      expect(Validators.kfupmEmail('   '), 'Enter your email');
    });

    test('rejects emails from other domains', () {
      expect(Validators.kfupmEmail('omar@gmail.com'),
          'Use your @kfupm.edu.sa email');
      expect(Validators.kfupmEmail('@kfupm.edu.sa'),
          'Use your @kfupm.edu.sa email');
    });

    test('rejects look-alike domains', () {
      const message = 'Use your @kfupm.edu.sa email';
      expect(Validators.kfupmEmail('omar@kfupm.edu.sa.com'), message);
      expect(Validators.kfupmEmail('omar@kfupm.edu'), message);
      expect(Validators.kfupmEmail('omar@student.kfupm.edu.sa'), message);
      expect(Validators.kfupmEmail('omarkfupm.edu.sa'), message);
    });

    test('rejects a broken email shape', () {
      const message = 'Use your @kfupm.edu.sa email';
      expect(Validators.kfupmEmail('omar ali@kfupm.edu.sa'), message);
      expect(Validators.kfupmEmail('omar@@kfupm.edu.sa'), message);
    });

    test('accepts a KFUPM email (any case, extra spaces)', () {
      expect(Validators.kfupmEmail('s202172030@kfupm.edu.sa'), isNull);
      expect(Validators.kfupmEmail('  Omar@KFUPM.edu.sa '), isNull);
    });

    test('accepts an all upper-case KFUPM email', () {
      expect(Validators.kfupmEmail('S202012345@KFUPM.EDU.SA'), isNull);
    });
  });

  group('AuthProvider.isKfupmEmail', () {
    test('ignores case and spaces around the email', () {
      expect(AuthProvider.isKfupmEmail(' NAIF@Kfupm.Edu.Sa '), isTrue);
      expect(AuthProvider.isKfupmEmail('naif@gmail.com'), isFalse);
    });
  });

  group('Password validators', () {
    test('sign in only needs a password', () {
      expect(Validators.password(''), 'Enter your password');
      expect(Validators.password('x'), isNull);
    });

    test('sign in does not check the length', () {
      expect(Validators.password(null), 'Enter your password');
      // Old accounts may have short passwords; the server decides.
      expect(Validators.password('123'), isNull);
    });

    test('sign up needs at least 6 characters', () {
      expect(Validators.newPassword(''), 'Enter a password');
      expect(Validators.newPassword('12345'), 'Use at least 6 characters');
      expect(Validators.newPassword('123456'), isNull);
    });

    test('sign up password edge cases', () {
      expect(Validators.newPassword(null), 'Enter a password');
      expect(Validators.newPassword('abc12'), 'Use at least 6 characters');
      expect(Validators.newPassword('abc123'), isNull);
      expect(Validators.newPassword('a much longer pass phrase'), isNull);
    });

    test('confirm password must match', () {
      expect(Validators.confirmPassword('', 'abcdef'), 'Repeat your password');
      expect(Validators.confirmPassword('abcdeg', 'abcdef'),
          'Passwords do not match');
      expect(Validators.confirmPassword('abcdef', 'abcdef'), isNull);
    });

    test('confirm password is exact (case and spaces count)', () {
      expect(
          Validators.confirmPassword(null, 'secret1'), 'Repeat your password');
      expect(Validators.confirmPassword('Secret1', 'secret1'),
          'Passwords do not match');
      expect(Validators.confirmPassword('secret1 ', 'secret1'),
          'Passwords do not match');
    });
  });

  group('Validators.name', () {
    test('needs at least 2 letters', () {
      expect(Validators.name('  '), 'Enter your name');
      expect(Validators.name('A'), 'Name is too short');
      expect(Validators.name('Naif'), isNull);
    });

    test('trims spaces before checking', () {
      expect(Validators.name(null), 'Enter your name');
      expect(Validators.name('  A  '), 'Name is too short');
      expect(Validators.name('Al'), isNull);
      expect(Validators.name('  Naif Alenizi  '), isNull);
    });
  });
}

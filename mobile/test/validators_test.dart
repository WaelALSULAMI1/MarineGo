import 'package:flutter_test/flutter_test.dart';
import 'package:marinego/l10n/auth_messages.dart';
import 'package:marinego/services/auth_service.dart';
import 'package:marinego/services/validators.dart';

import 'test_helpers.dart';

void main() {
  group('email', () {
    for (final input in [
      '12345',
      'abc',
      'abc@',
      '@example.com',
      'abc@example',
      'abc@@example.com',
      'abc@example..com',
      'abc@example.com.',
      'abc@.example.com',
      'abc@-example.com',
      'abc@exa mple.com',
      'first last@example.com',
      'abc@example.com@other.com',
      'abc,def@example.com',
      '<abc@example.com>',
      '${'a' * 250}@x.com',
    ]) {
      test('rejects "$input"', () => expect(validateEmail(input), InputError.invalidEmail));
    }

    for (final input in ['', '   ', '\t\n', null]) {
      test('requires a value for ${input == null ? 'null' : '"${input.replaceAll('\n', r'\n')}"'}', () {
        expect(validateEmail(input), InputError.required);
      });
    }

    for (final input in ['name@example.com', 'first.last+trips@mail.example.sa', 'a_b-c@sub-domain.example.co']) {
      test('accepts "$input"', () => expect(validateEmail(input), isNull));
    }

    test('accepts surrounding spaces and normalizes them away', () {
      expect(validateEmail('  Sara@Example.COM \t'), isNull);
      expect(normalizeEmail('  Sara@Example.COM \t'), 'sara@example.com');
    });

    test('accepts the longest address the database allows', () {
      final longest = '${'a' * 64}@${'b' * 63}.${'c' * 63}.${'d' * 58}.sa';
      expect(longest.length, maxEmailLength);
      expect(validateEmail(longest), isNull);
      expect(validateEmail('a$longest'), InputError.invalidEmail);
    });
  });

  group('new password (registration)', () {
    test('requires a value, including when only spaces are typed', () {
      expect(validateNewPassword(''), InputError.required);
      expect(validateNewPassword(null), InputError.required);
      expect(validateNewPassword('        '), InputError.required);
    });

    test('enforces the length boundaries', () {
      expect(validateNewPassword('abcdef1'), InputError.passwordTooShort);
      expect(validateNewPassword('abcdef12'), isNull);
      expect(validateNewPassword('a1${'b' * 126}'), isNull);
      expect(validateNewPassword('a1${'b' * 127}'), InputError.passwordTooLong);
    });

    test('needs at least one letter and one number', () {
      expect(validateNewPassword('12345678'), InputError.passwordNeedsLetterAndNumber);
      expect(validateNewPassword('password'), InputError.passwordNeedsLetterAndNumber);
      expect(validateNewPassword('!!!!!!!!'), InputError.passwordNeedsLetterAndNumber);
    });

    test('accepts Arabic letters and digits', () {
      expect(validateNewPassword('بحرأزرق٢٠٢٦'), isNull);
    });

    test('is not trimmed: surrounding spaces count towards the length', () {
      expect(validateNewPassword(' abc12 '), InputError.passwordTooShort);
      expect(validateNewPassword(' abc123 '), isNull);
    });
  });

  group('sign-in password', () {
    test('only requires a value, without applying the registration policy', () {
      expect(validateSignInPassword('123'), isNull);
      expect(validateSignInPassword('short'), isNull);
      expect(validateSignInPassword(''), InputError.required);
      expect(validateSignInPassword('   '), InputError.required);
    });
  });

  group('password confirmation', () {
    test('must exactly match, including spaces and letter case', () {
      expect(validatePasswordConfirmation('Harbour2026', 'Harbour2026'), isNull);
      expect(validatePasswordConfirmation('Harbour2026', 'harbour2026'), InputError.passwordMismatch);
      expect(validatePasswordConfirmation('Harbour2026', 'Harbour2026 '), InputError.passwordMismatch);
      expect(validatePasswordConfirmation('Harbour2026', ''), InputError.required);
    });
  });

  group('names', () {
    test('are required, trimmed and length-checked like the server', () {
      for (final blank in ['', '   ', '\t\n', null]) {
        expect(validateFullName(blank), InputError.required);
      }
      expect(validateFullName(' A '), InputError.textTooShort);
      expect(validateFullName('  Al  '), isNull);
      expect(validateFullName('a' * 150), isNull);
      expect(validateFullName('a' * 151), InputError.textTooLong);
    });

    test('collapse repeated spaces between name parts before checking the length', () {
      expect(normalizeName('  Sara   Al  Test '), 'Sara Al Test');
      expect(validateFullName('${'a' * 148}   b'), isNull);
      expect(validateFullName('${'a' * 149}   b'), InputError.textTooLong);
    });

    for (final name in [
      'سارة',
      'محمد عبدالله',
      'مُحَمَّد',
      'عبد الرحمن الغامدي',
      'Sara Test',
      "O'Brien",
      'Jean-Luc',
      'Ali Jr.',
      'José Müller',
      'Zoë O’Neil',
    ]) {
      test('accepts "$name"', () => expect(validateFullName(name), isNull));
    }

    for (final (name, error) in [
      ('12345', InputError.nameNeedsLetters),
      ('!!!', InputError.nameNeedsLetters),
      ('Sara2', InputError.invalidName),
      ('sara@example.com', InputError.invalidName),
      ('Sara_Test', InputError.invalidName),
      ('<b>Sara</b>', InputError.invalidName),
      ('Red & Sea', InputError.invalidName),
    ]) {
      test('rejects "$name"', () => expect(validateFullName(name), error));
    }

    test('business names may also contain digits and a few more symbols', () {
      expect(validateBusinessName('7 Seas Boats'), isNull);
      expect(validateBusinessName('Reef & Sail (Jeddah)'), isNull);
      expect(validateBusinessName('شراع الأفق'), isNull);
      expect(validateBusinessName('2026'), InputError.nameNeedsLetters);
      expect(validateBusinessName('Boats@Sea'), InputError.invalidName);
      expect(validateBusinessName(' '), InputError.required);
    });
  });

  group('messages', () {
    test('every validation error has Arabic and English text', () {
      for (final error in InputError.values) {
        expect(inputErrorText(error, arabic), isNotEmpty);
        expect(inputErrorText(error, english), isNot(inputErrorText(error, arabic)));
      }
      expect(inputErrorText(InputError.passwordTooShort, arabic), 'أدخل 8 أحرف على الأقل');
      expect(inputErrorText(InputError.textTooShort, arabic), 'أدخل حرفين على الأقل');
      expect(inputErrorText(InputError.passwordTooShort, english), 'Enter at least 8 characters');
    });
  });

  group('Firebase error codes', () {
    test('wrong password and unknown email give the same message', () {
      final codes = ['wrong-password', 'user-not-found', 'invalid-credential', 'INVALID_LOGIN_CREDENTIALS'];
      expect(codes.map(authFailureFromCode).toSet(), {AuthFailure.invalidCredentials});
    });

    test('maps the other documented codes', () {
      expect(authFailureFromCode('email-already-in-use'), AuthFailure.emailInUse);
      expect(authFailureFromCode('weak-password'), AuthFailure.weakPassword);
      expect(authFailureFromCode('invalid-email'), AuthFailure.invalidEmail);
      expect(authFailureFromCode('user-disabled'), AuthFailure.accountDisabled);
      expect(authFailureFromCode('too-many-requests'), AuthFailure.tooManyAttempts);
      expect(authFailureFromCode('network-request-failed'), AuthFailure.network);
      expect(authFailureFromCode('user-token-expired'), AuthFailure.sessionExpired);
      expect(authFailureFromCode('something-new'), AuthFailure.unavailable);
    });

    test('every failure has Arabic and English text', () {
      for (final failure in AuthFailure.values) {
        expect(authFailureText(failure, arabic), isNotEmpty);
        expect(authFailureText(failure, english), isNot(authFailureText(failure, arabic)));
      }
    });
  });
}

import 'dart:convert';

import 'package:calendar_craft/data/auth_storage.dart';
import 'package:calendar_craft/state/auth_controller.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _now = DateTime(2026, 12, 29, 10, 15);

Future<AuthController> _loaded(AuthStorage storage) async {
  final auth = AuthController(storage: storage, clock: () => _now);
  await auth.load();
  return auth;
}

void main() {
  group('sign up', () {
    test('creates a local account, signs in and persists a hashed credential', () async {
      final storage = InMemoryAuthStorage();
      final auth = await _loaded(storage);

      expect(auth.isLoaded, isTrue);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.hasAccounts, isFalse);
      expect(auth.currentUser, isNull);

      final result = await auth.signUp(
        name: '  Alex   Morgan ',
        email: '  Alex.Morgan@Example.COM ',
        password: 'craft1234',
      );

      expect(result.success, isTrue);
      expect(auth.isAuthenticated, isTrue);
      expect(auth.hasAccounts, isTrue);
      expect(auth.currentUser!.name, 'Alex Morgan');
      expect(auth.currentUser!.email, 'alex.morgan@example.com');
      expect(auth.currentUser!.initials, 'AM');
      expect(auth.currentUser!.firstName, 'Alex');
      expect(auth.lastEmail, 'alex.morgan@example.com');

      // The plaintext password must never be written to storage.
      expect(storage.data, isNotNull);
      expect(storage.data, isNot(contains('craft1234')));
      final decoded = jsonDecode(storage.data!) as Map<String, dynamic>;
      expect(decoded['activeUserId'], auth.currentUser!.id);
      expect(decoded['accounts'], hasLength(1));
      final account = (decoded['accounts'] as List).single as Map<String, dynamic>;
      expect(account['salt'], isA<String>());
      expect(account['passwordHash'], isA<String>());
      expect(account['passwordHash'], isNot('craft1234'));

      // A fresh controller restores both the account and its session.
      final restored = await _loaded(storage);
      expect(restored.isAuthenticated, isTrue);
      expect(restored.currentUser!.id, auth.currentUser!.id);
      expect(restored.currentUser!.name, 'Alex Morgan');
    });

    test('rejects invalid names, emails and weak passwords', () async {
      final storage = InMemoryAuthStorage();
      final auth = await _loaded(storage);

      final blankName = await auth.signUp(
        name: '   ',
        email: 'alex@example.com',
        password: 'craft1234',
      );
      expect(blankName.success, isFalse);
      expect(blankName.message, 'Enter your name.');

      final shortName = await auth.signUp(
        name: 'A',
        email: 'alex@example.com',
        password: 'craft1234',
      );
      expect(shortName.success, isFalse);
      expect(shortName.message, contains('at least 2'));

      for (final email in ['', 'alex', 'alex@', 'alex@example', 'a b@example.com']) {
        final result = await auth.signUp(
          name: 'Alex Morgan',
          email: email,
          password: 'craft1234',
        );
        expect(result.success, isFalse, reason: 'email "$email" should fail');
        expect(result.message, isNotNull);
      }

      final shortPassword = await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: 'abc123',
      );
      expect(shortPassword.success, isFalse);
      expect(shortPassword.message, contains('at least 8'));

      final lettersOnly = await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: 'onlyletters',
      );
      expect(lettersOnly.success, isFalse);
      expect(lettersOnly.message, contains('one letter and one number'));

      final digitsOnly = await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: '12345678',
      );
      expect(digitsOnly.success, isFalse);
      expect(digitsOnly.message, contains('one letter and one number'));

      expect(auth.hasAccounts, isFalse);
      expect(auth.isAuthenticated, isFalse);
      expect(storage.data, isNull);
    });

    test('rejects a duplicate email regardless of case or whitespace', () async {
      final storage = InMemoryAuthStorage();
      final auth = await _loaded(storage);
      await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: 'craft1234',
      );
      final firstId = auth.currentUser!.id;

      final duplicate = await auth.signUp(
        name: 'Someone Else',
        email: '  ALEX@example.com ',
        password: 'another123',
      );

      expect(duplicate.success, isFalse);
      expect(duplicate.message, contains('already exists'));
      expect(auth.currentUser!.id, firstId);
      final decoded = jsonDecode(storage.data!) as Map<String, dynamic>;
      expect(decoded['accounts'], hasLength(1));
    });

    test('salts and hashes identical passwords differently per account', () async {
      final storage = InMemoryAuthStorage();
      final auth = await _loaded(storage);
      await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: 'craft1234',
      );
      await auth.logOut();
      await auth.signUp(
        name: 'Jamie Rivera',
        email: 'jamie@example.com',
        password: 'craft1234',
      );

      final decoded = jsonDecode(storage.data!) as Map<String, dynamic>;
      final accounts = (decoded['accounts'] as List)
          .cast<Map<String, dynamic>>();
      expect(accounts, hasLength(2));
      expect(accounts[0]['salt'], isNot(accounts[1]['salt']));
      expect(accounts[0]['passwordHash'], isNot(accounts[1]['passwordHash']));
    });
  });

  group('log in', () {
    test('validates credentials and restores the matching account', () async {
      final storage = InMemoryAuthStorage();
      final auth = await _loaded(storage);
      await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: 'craft1234',
      );
      final alexId = auth.currentUser!.id;
      await auth.logOut();
      await auth.signUp(
        name: 'Jamie Rivera',
        email: 'jamie@example.com',
        password: 'studio5678',
      );
      await auth.logOut();

      final empty = await auth.logIn(email: '', password: '');
      expect(empty.success, isFalse);
      expect(empty.message, 'Enter your email and password.');

      final wrongPassword = await auth.logIn(
        email: 'alex@example.com',
        password: 'wrongpass1',
      );
      expect(wrongPassword.success, isFalse);
      expect(wrongPassword.message, 'Email or password is incorrect.');
      expect(auth.isAuthenticated, isFalse);

      final unknownEmail = await auth.logIn(
        email: 'nobody@example.com',
        password: 'craft1234',
      );
      expect(unknownEmail.success, isFalse);
      // Same generic message so accounts cannot be enumerated.
      expect(unknownEmail.message, wrongPassword.message);
      expect(auth.isAuthenticated, isFalse);

      // Password from another account must not unlock this one.
      final crossed = await auth.logIn(
        email: 'alex@example.com',
        password: 'studio5678',
      );
      expect(crossed.success, isFalse);

      final ok = await auth.logIn(
        email: '  ALEX@Example.com ',
        password: 'craft1234',
      );
      expect(ok.success, isTrue);
      expect(auth.currentUser!.id, alexId);
      expect(auth.currentUser!.name, 'Alex Morgan');
      expect(auth.lastEmail, 'alex@example.com');

      final restored = await _loaded(storage);
      expect(restored.currentUser!.id, alexId);
    });

    test('rememberMe false signs in for this run only', () async {
      final storage = InMemoryAuthStorage();
      final auth = await _loaded(storage);
      await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: 'craft1234',
      );
      await auth.logOut();

      final result = await auth.logIn(
        email: 'alex@example.com',
        password: 'craft1234',
        rememberMe: false,
      );
      expect(result.success, isTrue);
      expect(auth.isAuthenticated, isTrue);

      final decoded = jsonDecode(storage.data!) as Map<String, dynamic>;
      expect(decoded['activeUserId'], isNull);
      expect(decoded['accounts'], hasLength(1));

      // Next launch starts signed out, but the account remains available.
      final restored = await _loaded(storage);
      expect(restored.isAuthenticated, isFalse);
      expect(restored.hasAccounts, isTrue);
      expect(restored.lastEmail, 'alex@example.com');
      final again = await restored.logIn(
        email: 'alex@example.com',
        password: 'craft1234',
      );
      expect(again.success, isTrue);
    });
  });

  group('log out', () {
    test('ends the session while keeping accounts and preferences data', () async {
      final storage = InMemoryAuthStorage();
      final auth = await _loaded(storage);
      await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: 'craft1234',
      );
      final id = auth.currentUser!.id;

      await auth.logOut();

      expect(auth.isAuthenticated, isFalse);
      expect(auth.currentUser, isNull);
      expect(auth.hasAccounts, isTrue);
      expect(auth.lastEmail, 'alex@example.com');
      final decoded = jsonDecode(storage.data!) as Map<String, dynamic>;
      expect(decoded['activeUserId'], isNull);
      expect(decoded['accounts'], hasLength(1));

      final restored = await _loaded(storage);
      expect(restored.isAuthenticated, isFalse);
      expect(restored.hasAccounts, isTrue);
      expect(restored.lastEmail, 'alex@example.com');

      // The same account can sign back in after logging out.
      final login = await restored.logIn(
        email: 'alex@example.com',
        password: 'craft1234',
      );
      expect(login.success, isTrue);
      expect(restored.currentUser!.id, id);
    });

    test('is safe to call when already signed out', () async {
      final auth = await _loaded(InMemoryAuthStorage());
      await auth.logOut();
      expect(auth.isAuthenticated, isFalse);
    });
  });

  group('load resilience', () {
    test('recovers from corrupt storage and allows a fresh sign up', () async {
      final storage = InMemoryAuthStorage('{not valid json');
      final auth = await _loaded(storage);

      expect(auth.isLoaded, isTrue);
      expect(auth.hasAccounts, isFalse);
      expect(auth.isAuthenticated, isFalse);

      final result = await auth.signUp(
        name: 'Alex Morgan',
        email: 'alex@example.com',
        password: 'craft1234',
      );
      expect(result.success, isTrue);
      expect(auth.isAuthenticated, isTrue);
    });

    test('ignores malformed account entries and orphaned sessions', () async {
      final storage = InMemoryAuthStorage(
        jsonEncode({
          'version': 99,
          'accounts': [
            'not a map',
            {'user': 'nope'},
            {'salt': '', 'passwordHash': ''},
          ],
          'activeUserId': 'missing_user',
          'lastEmail': 42,
        }),
      );
      final auth = await _loaded(storage);

      expect(auth.isLoaded, isTrue);
      expect(auth.hasAccounts, isFalse);
      expect(auth.isAuthenticated, isFalse);
      expect(auth.lastEmail, isNull);
    });

    test('password strength grows with length, variety and symbols', () {
      expect(AuthController.passwordStrength(''), 0);
      expect(AuthController.passwordStrength('short'), 1);
      expect(AuthController.passwordStrength('craft1234'), 2);
      expect(AuthController.passwordStrength('craft12345678'), 3);
      expect(AuthController.passwordStrength('Craft1234567!'), 4);
    });
  });
}

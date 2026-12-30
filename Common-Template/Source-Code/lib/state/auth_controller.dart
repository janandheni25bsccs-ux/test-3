import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

import '../data/auth_storage.dart';
import '../models/user_account.dart';

/// Outcome of a sign-up or sign-in attempt, with a user-presentable message.
class AuthResult {
  const AuthResult._({required this.success, this.message});

  const AuthResult.success() : this._(success: true);
  const AuthResult.failure(String message)
    : this._(success: false, message: message);

  final bool success;
  final String? message;
}

/// One local account plus the credential material kept on this device.
class _AccountRecord {
  _AccountRecord({
    required this.user,
    required this.salt,
    required this.passwordHash,
  });

  final UserAccount user;
  final String salt;
  final String passwordHash;

  Map<String, dynamic> toJson() => {
    'user': user.toJson(),
    'salt': salt,
    'passwordHash': passwordHash,
  };

  static _AccountRecord? tryParse(Object? raw) {
    if (raw is! Map) return null;
    try {
      final map = Map<String, dynamic>.from(raw);
      final userRaw = map['user'];
      final salt = map['salt'];
      final hash = map['passwordHash'];
      if (userRaw is! Map || salt is! String || hash is! String) return null;
      if (salt.isEmpty || hash.isEmpty) return null;
      return _AccountRecord(
        user: UserAccount.fromJson(Map<String, dynamic>.from(userRaw)),
        salt: salt,
        passwordHash: hash,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Offline-first account controller.
///
/// Accounts live only on this device. Passwords are stored as salted,
/// iterated HMAC-SHA256 hashes; the plaintext password is never persisted.
class AuthController extends ChangeNotifier {
  AuthController({
    required AuthStorage storage,
    DateTime Function()? clock,
    math.Random? random,
  }) : _store = storage,
       _clock = clock ?? DateTime.now,
       _random = random ?? math.Random.secure();

  static const int storageVersion = 1;
  static const int minPasswordLength = 8;
  static const int _hashIterations = 10000;
  static final RegExp _emailPattern = RegExp(
    r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$',
  );

  final AuthStorage _store;
  final DateTime Function() _clock;
  final math.Random _random;

  final List<_AccountRecord> _accounts = <_AccountRecord>[];
  String? _activeUserId;
  String? _lastEmail;
  bool _loaded = false;
  bool _hasLegacySession = false;
  bool _rememberSession = true;
  int _idCounter = 0;

  bool get isLoaded => _loaded;
  UserAccount? get currentUser {
    final id = _activeUserId;
    if (id == null) return null;
    for (final account in _accounts) {
      if (account.user.id == id) return account.user;
    }
    return null;
  }

  bool get isAuthenticated => currentUser != null;
  bool get hasAccounts => _accounts.isNotEmpty;

  /// Email to prefill on the login form (the last account that signed in).
  String? get lastEmail => _lastEmail;

  // ── Validation helpers ────────────────────────────────────────────────────

  static String? validateName(String? value) {
    final name = (value ?? '').trim();
    if (name.isEmpty) return 'Enter your name.';
    if (name.length < 2) return 'Your name needs at least 2 characters.';
    if (name.length > 80) return 'Keep your name under 80 characters.';
    return null;
  }

  static String? validateEmail(String? value) {
    final email = (value ?? '').trim();
    if (email.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(email)) {
      return 'Enter a valid email, like you@example.com.';
    }
    return null;
  }

  static String? validatePassword(String? value, {bool forSignUp = false}) {
    final password = value ?? '';
    if (password.isEmpty) return 'Enter your password.';
    if (!forSignUp) return null;
    if (password.length < minPasswordLength) {
      return 'Use at least $minPasswordLength characters.';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
        !RegExp(r'\d').hasMatch(password)) {
      return 'Include at least one letter and one number.';
    }
    return null;
  }

  static int passwordStrength(String password) {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= minPasswordLength) score++;
    if (RegExp(r'[A-Za-z]').hasMatch(password) &&
        RegExp(r'\d').hasMatch(password)) {
      score++;
    }
    if (password.length >= 12) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password) ||
        (RegExp(r'[a-z]').hasMatch(password) &&
            RegExp(r'[A-Z]').hasMatch(password))) {
      score++;
    }
    return math.max(1, score);
  }

  // ── Loading & persistence ─────────────────────────────────────────────────

  Future<void> load() async {
    String? raw;
    try {
      raw = await _store.read();
    } catch (_) {
      raw = null;
    }

    _accounts.clear();
    _activeUserId = null;
    _lastEmail = null;
    _hasLegacySession = false;

    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _restore(Map<String, dynamic>.from(decoded));
        }
      } catch (_) {
        // Corrupt payload: start with a clean account list instead of crashing.
        _accounts.clear();
        _activeUserId = null;
        _lastEmail = null;
      }
    }

    _loaded = true;
    notifyListeners();
    if (_hasLegacySession) {
      _hasLegacySession = false;
      await _persist();
    }
  }

  void _restore(Map<String, dynamic> data) {
    final rawAccounts = data['accounts'];
    if (rawAccounts is List) {
      for (final entry in rawAccounts) {
        final record = _AccountRecord.tryParse(entry);
        if (record != null) _accounts.add(record);
      }
    }

    final active = data['activeUserId'];
    if (active is String && _accounts.any((a) => a.user.id == active)) {
      _activeUserId = active;
      _rememberSession = true;
    } else {
      _activeUserId = null;
      _rememberSession = false;
      _hasLegacySession = active != null;
    }

    final last = data['lastEmail'];
    _lastEmail = last is String && last.isNotEmpty ? last : null;
  }

  Future<void> _persist() async {
    final payload = <String, dynamic>{
      'version': storageVersion,
      'accounts': _accounts.map((account) => account.toJson()).toList(),
      'activeUserId': _rememberSession ? _activeUserId : null,
      'lastEmail': _lastEmail,
    };
    try {
      await _store.write(jsonEncode(payload));
    } catch (_) {
      // Persistence is best-effort; the in-memory session still works.
    }
  }

  // ── Account lifecycle ─────────────────────────────────────────────────────

  Future<AuthResult> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final nameError = validateName(name);
    if (nameError != null) return AuthResult.failure(nameError);
    final emailError = validateEmail(email);
    if (emailError != null) return AuthResult.failure(emailError);
    final passwordError = validatePassword(password, forSignUp: true);
    if (passwordError != null) return AuthResult.failure(passwordError);

    final normalizedName = name.trim().replaceAll(RegExp(r'\s+'), ' ');
    final normalizedEmail = _normalizeEmail(email);
    if (_accounts.any((account) => account.user.email == normalizedEmail)) {
      return const AuthResult.failure(
        'An account with this email already exists. Try signing in instead.',
      );
    }

    final salt = _newSalt();
    final passwordHash = _deriveHash(password, salt);
    final now = _clock();
    String id;
    do {
      _idCounter++;
      id = 'user_${now.microsecondsSinceEpoch}_$_idCounter';
    } while (_accounts.any((account) => account.user.id == id));
    final user = UserAccount(
      id: id,
      name: normalizedName,
      email: normalizedEmail,
      createdAt: now,
    );
    _accounts.add(
      _AccountRecord(user: user, salt: salt, passwordHash: passwordHash),
    );
    _activeUserId = user.id;
    _rememberSession = true;
    _lastEmail = user.email;
    await _persist();
    notifyListeners();
    return const AuthResult.success();
  }

  Future<AuthResult> logIn({
    required String email,
    required String password,
    bool rememberMe = true,
  }) async {
    final normalizedEmail = _normalizeEmail(email);
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return const AuthResult.failure('Enter your email and password.');
    }

    _AccountRecord? match;
    for (final account in _accounts) {
      if (account.user.email == normalizedEmail) {
        match = account;
        break;
      }
    }

    // Always derive a hash so unknown emails are not noticeably faster.
    final salt = match?.salt ?? 'AAAAAAAAAAAAAAAAAAAAAA==';
    final candidateHash = _deriveHash(password, salt);
    final valid =
        match != null && _constantTimeEquals(candidateHash, match.passwordHash);
    if (!valid) {
      return const AuthResult.failure('Email or password is incorrect.');
    }

    _activeUserId = match.user.id;
    _rememberSession = rememberMe;
    _lastEmail = match.user.email;
    await _persist();
    notifyListeners();
    return const AuthResult.success();
  }

  Future<void> logOut() async {
    final current = currentUser;
    if (current != null) _lastEmail = current.email;
    _activeUserId = null;
    _rememberSession = false;
    await _persist();
    notifyListeners();
  }

  String _normalizeEmail(String email) => email.trim().toLowerCase();

  String _newSalt() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  /// PBKDF2-style iterated HMAC-SHA256 with a single 256-bit output block.
  String _deriveHash(String password, String salt) {
    final hmac = Hmac(sha256, utf8.encode(password));
    var block = hmac.convert([...utf8.encode(salt), 0, 0, 0, 1]).bytes;
    final result = List<int>.of(block);
    for (var i = 1; i < _hashIterations; i++) {
      block = hmac.convert(block).bytes;
      for (var j = 0; j < result.length; j++) {
        result[j] ^= block[j];
      }
    }
    return base64UrlEncode(result);
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return difference == 0;
  }
}

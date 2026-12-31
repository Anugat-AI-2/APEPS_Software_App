import 'dart:async';

import 'package:amazon_cognito_identity_dart_2/cognito.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../accounts.dart';
import '../store.dart';
import 'api.dart' show Api;

/// The company's own sign-in, the same one the website uses.
class CompanyAccounts implements Accounts {
  CompanyAccounts(String pool, String client, SharedPreferences memory,
      {String? endpoint})
      : _pool = CognitoUserPool(pool, client,
            endpoint: endpoint, storage: _Kept(memory));
  final CognitoUserPool _pool;
  CognitoUser? _user;
  bool _in = false;
  Future<CognitoUserSession>? _asking;

  @override
  bool get signedIn => _in;

  @override
  Future<void> restore() async {
    _user = await _pool.getCurrentUser();
    _in = _user != null;
  }

  @override
  Future<bool> signIn(String email, String password) => _plainly(() async {
        final user = _user = CognitoUser(email, _pool);
        try {
          await user.authenticateUser(
              AuthenticationDetails(username: email, password: password));
        } on CognitoUserNewPasswordRequiredException {
          return false;
        }
        _in = true;
        return true;
      });

  @override
  Future<void> firstPassword(String password) => _plainly(() async {
        await _user!.sendNewPasswordRequiredAnswer(password);
        _in = true;
      });

  @override
  Future<void> sendCode(String email) =>
      _plainly(() => CognitoUser(email, _pool).forgotPassword());

  @override
  Future<void> newPassword(String email, String code, String password) =>
      _plainly(() => CognitoUser(email, _pool).confirmPassword(code, password));

  @override
  Future<void> signOut() async {
    final user = _user;
    _user = null;
    _in = false;
    _asking = null;
    if (user == null) return;
    try {
      // Without a connection it is still forgotten on this phone.
      await user.signOut(revokeRefreshToken: true).timeout(const Duration(seconds: 6));
    } catch (_) {
      await user.clearCachedTokens();
    }
  }

  /// Fresh for as long as the person stays signed in. Asked once even when
  /// ten pages need it.
  Future<CognitoUserSession> _session() =>
      _asking ??= _plainly(() async {
        final session = await _user?.getSession();
        if (session == null) throw const ApiProblem('Please sign in again.', 401);
        return session;
      }).whenComplete(() => _asking = null);

  @override
  Future<Map<String, String>> proof() async =>
      {'authorization': 'Bearer ${(await _session()).getIdToken().getJwtToken()}'};

  @override
  Future<String?> accessToken() async =>
      (await _session()).getAccessToken().getJwtToken();

  /// Turns what went wrong into words, with the same meaning as the website's.
  static Future<T> _plainly<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on ApiProblem {
      rethrow;
    } on CognitoClientException catch (e) {
      throw switch (e.code) {
        'NotAuthorizedException' || 'UserNotFoundException' =>
          const ApiProblem('The email or password is not right.', 401),
        'PasswordResetRequiredException' => const ApiProblem(
            'Your password has to be changed. Tap "Forgot password".'),
        'CodeMismatchException' => const ApiProblem('That code is not right.'),
        'ExpiredCodeException' =>
          const ApiProblem('That code is too old. Ask for a new one.'),
        'LimitExceededException' || 'TooManyRequestsException' ||
        'TooManyFailedAttemptsException' =>
          const ApiProblem('Too many tries. Wait a few minutes and try again.'),
        'InvalidPasswordException' =>
          const ApiProblem('This password is too easy. Try a longer one.'),
        'InvalidParameterException' => const ApiProblem(
            'This account cannot do that yet. Please ask your administrator.'),
        _ => const ApiProblem('Sign-in did not work. Please try again.'),
      };
    } on TimeoutException {
      throw const ApiProblem(Api.noConnection);
    } on http.ClientException {
      throw const ApiProblem(Api.noConnection);
    } catch (e) {
      // The package throws a plain Exception when it has nothing stored.
      throw '$e'.contains('uthenticate')
          ? const ApiProblem('Please sign in again.', 401)
          : const ApiProblem(Api.noConnection);
    }
  }
}

/// Keeps the sign-in in this app's own storage, which other apps cannot read.
class _Kept extends CognitoStorage {
  _Kept(this.memory);
  final SharedPreferences memory;
  static const _own = 'apeps.signin.';

  @override
  Future<String?> getItem(String key) async => memory.getString('$_own$key');
  @override
  Future<dynamic> setItem(String key, dynamic value) async {
    if (value == null) return removeItem(key);
    await memory.setString('$_own$key', '$value');
    return value;
  }

  @override
  Future<dynamic> removeItem(String key) => memory.remove('$_own$key');
  @override
  Future<void> clear() async {
    for (final k in memory.getKeys().where((k) => k.startsWith(_own)).toList()) {
      await memory.remove(k);
    }
  }
}

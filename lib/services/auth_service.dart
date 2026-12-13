import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Service for storing and retrieving authentication state.
///
/// Tokens are stored in the platform keychain/keystore. Legacy plaintext
/// SharedPreferences sessions are migrated once and removed.
class AuthService {
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';

  /// Emits when any API client receives a 401, so the app can leave
  /// authenticated screens and return to login.
  static final ValueNotifier<int> sessionExpired = ValueNotifier<int>(0);

  final FlutterSecureStorage _storage;

  AuthService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  /// Retrieve the stored auth token, if any.
  Future<String?> getToken() async {
    await _migrateLegacySession();
    final token = await _storage.read(key: _tokenKey);
    return token == null || token.isEmpty ? null : token;
  }

  /// Retrieve the stored user data, if any.
  Future<Map<String, dynamic>?> getUser() async {
    await _migrateLegacySession();
    final userJson = await _storage.read(key: _userKey);
    if (userJson == null) {
      return null;
    }
    try {
      final decoded = jsonDecode(userJson);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Store the auth token and user data after a successful login.
  Future<void> saveSession(String token, Map<String, dynamic> user) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _userKey, value: jsonEncode(user));
    await _clearLegacyPrefs();
  }

  /// Clear the stored token and user data (logout).
  Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _userKey);
    await _clearLegacyPrefs();
    await _clearLocalProgress();
  }

  /// Whether the stored user has a coach role.
  Future<bool> isCoach() async {
    final user = await getUser();
    if (user == null) {
      return false;
    }
    final role = user['role']?.toString().toLowerCase();
    return role == 'coach' || role == 'admin';
  }

  /// Whether a stored session exists.
  Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  Future<void> _migrateLegacySession() async {
    final secureToken = await _storage.read(key: _tokenKey);
    if (secureToken != null && secureToken.isNotEmpty) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final legacyToken = prefs.getString(_tokenKey);
    if (legacyToken == null || legacyToken.isEmpty) {
      return;
    }

    await _storage.write(key: _tokenKey, value: legacyToken);
    final legacyUser = prefs.getString(_userKey);
    if (legacyUser != null && legacyUser.isNotEmpty) {
      await _storage.write(key: _userKey, value: legacyUser);
    }
    await _clearLegacyPrefs();
  }

  Future<void> _clearLegacyPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userKey);
  }

  Future<void> _clearLocalProgress() async {
    final prefs = await SharedPreferences.getInstance();
    final progressKeys = prefs
        .getKeys()
        .where((key) => key.startsWith('exercise_set_progress_'))
        .toList();

    for (final key in progressKeys) {
      await prefs.remove(key);
    }
  }
}

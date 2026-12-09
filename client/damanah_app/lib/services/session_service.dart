import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Session token and user profile live in secure storage
/// (Android Keystore / iOS Keychain; encrypted storage on web).
/// Sessions saved by older versions in SharedPreferences are moved over once.
class SessionService {
  static const _kToken = "token";
  static const _kUser = "user";

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static Future<void> saveSession({
    required String token,
    required Map<String, dynamic> user,
  }) async {
    await _storage.write(key: _kToken, value: token);
    await _storage.write(key: _kUser, value: jsonEncode(user));
  }

  static Future<String?> getToken() async {
    await _migrateLegacy();
    return _storage.read(key: _kToken);
  }

  static Future<Map<String, dynamic>?> getUser() async {
    await _migrateLegacy();
    final raw = await _storage.read(key: _kUser);
    if (raw == null) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> clear() async {
    await _storage.delete(key: _kToken);
    await _storage.delete(key: _kUser);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kToken);
    await prefs.remove(_kUser);
  }

  static bool _migrated = false;

  static Future<void> _migrateLegacy() async {
    if (_migrated) return;
    _migrated = true;
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_kToken);
    final user = prefs.getString(_kUser);
    if (token != null && await _storage.read(key: _kToken) == null) {
      await _storage.write(key: _kToken, value: token);
      if (user != null) await _storage.write(key: _kUser, value: user);
    }
    await prefs.remove(_kToken);
    await prefs.remove(_kUser);
  }
}

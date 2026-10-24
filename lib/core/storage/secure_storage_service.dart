import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistent app storage.
///
/// Native platforms use FlutterSecureStorage. Flutter Web uses
/// SharedPreferences (browser localStorage) for reliable reload/browser-close
/// persistence, with a one-time migration attempt from older secure-storage
/// values so users don't have to log in again unnecessarily.
class SecureStorageService {
  SecureStorageService();

  static const String _accessTokenKey = 'access_token';
  static const String _businessBrandColorPrefix = 'business_brand_color_';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _adminAccessTokenKey = 'support_admin_access_token';
  static const String _adminRefreshTokenKey = 'support_admin_refresh_token';
  static const String _supportSessionActiveKey = 'support_session_active';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<void> _writeValue({required String key, required String value}) async {
    if (kIsWeb) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(key, value);
      return;
    }

    await _storage.write(key: key, value: value);
  }

  Future<String?> _readValue(String key) async {
    if (!kIsWeb) {
      return _storage.read(key: key);
    }

    final preferences = await SharedPreferences.getInstance();
    final storedValue = preferences.getString(key);
    if (storedValue != null && storedValue.isNotEmpty) {
      return storedValue;
    }

    // Migrate values written by an older FlutterSecureStorage web build.
    try {
      final legacyValue = await _storage.read(key: key);
      if (legacyValue != null && legacyValue.isNotEmpty) {
        await preferences.setString(key, legacyValue);
        return legacyValue;
      }
    } catch (error) {
      debugPrint('WEB STORAGE LEGACY READ SKIPPED: $error');
    }

    return null;
  }

  Future<void> _deleteValue(String key) async {
    if (kIsWeb) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(key);
      // Also remove any legacy value, if one exists.
      try {
        await _storage.delete(key: key);
      } catch (error) {
        debugPrint('WEB STORAGE LEGACY DELETE SKIPPED: $error');
      }
      return;
    }

    await _storage.delete(key: key);
  }

  Future<void> saveAccessToken(String token) =>
      _writeValue(key: _accessTokenKey, value: token);

  Future<String?> getAccessToken() => _readValue(_accessTokenKey);

  Future<void> deleteAccessToken() => _deleteValue(_accessTokenKey);

  Future<void> saveBusinessBrandColor({
    required String businessId,
    required String colorValue,
  }) =>
      _writeValue(
        key: '$_businessBrandColorPrefix$businessId',
        value: colorValue,
      );

  Future<String?> getBusinessBrandColor(String businessId) =>
      _readValue('$_businessBrandColorPrefix$businessId');

  Future<void> clearAll() async {
    if (!kIsWeb) {
      await _storage.deleteAll();
      return;
    }

    final preferences = await SharedPreferences.getInstance();
    final appKeys = preferences.getKeys().where((key) =>
        key == _accessTokenKey ||
        key == _refreshTokenKey ||
        key == _adminAccessTokenKey ||
        key == _adminRefreshTokenKey ||
        key == _supportSessionActiveKey ||
        key.startsWith(_businessBrandColorPrefix));
    for (final key in appKeys.toList()) {
      await preferences.remove(key);
    }

    try {
      await _storage.deleteAll();
    } catch (error) {
      debugPrint('WEB STORAGE LEGACY CLEAR SKIPPED: $error');
    }
  }

  Future<void> saveRefreshToken(String token) =>
      _writeValue(key: _refreshTokenKey, value: token);

  Future<String?> getRefreshToken() => _readValue(_refreshTokenKey);

  Future<void> deleteRefreshToken() => _deleteValue(_refreshTokenKey);

  // Preserve the admin session before switching accounts.
  Future<void> beginBusinessSupportSession({
    required String businessAccessToken,
  }) async {
    final currentAccessToken = await getAccessToken();
    final currentRefreshToken = await getRefreshToken();

    if (currentAccessToken == null || currentAccessToken.isEmpty) {
      throw StateError('No active admin session to preserve.');
    }

    if (await isBusinessSupportSessionActive()) {
      throw StateError('A support session is already active.');
    }

    await _writeValue(key: _adminAccessTokenKey, value: currentAccessToken);
    if (currentRefreshToken != null && currentRefreshToken.isNotEmpty) {
      await _writeValue(key: _adminRefreshTokenKey, value: currentRefreshToken);
    } else {
      await _deleteValue(_adminRefreshTokenKey);
    }

    try {
      // Do not let the business session use the admin refresh token.
      await deleteRefreshToken();
      await saveAccessToken(businessAccessToken);
      await _writeValue(key: _supportSessionActiveKey, value: 'true');
    } catch (_) {
      await saveAccessToken(currentAccessToken);
      if (currentRefreshToken != null && currentRefreshToken.isNotEmpty) {
        await saveRefreshToken(currentRefreshToken);
      } else {
        await deleteRefreshToken();
      }
      await clearPreservedAdminSession();
      rethrow;
    }
  }

  Future<bool> isBusinessSupportSessionActive() async =>
      await _readValue(_supportSessionActiveKey) == 'true';

  // Restore the original admin session.
  Future<bool> restoreAdminSession() async {
    if (!await isBusinessSupportSessionActive()) return false;

    final adminAccessToken = await _readValue(_adminAccessTokenKey);
    if (adminAccessToken == null || adminAccessToken.isEmpty) return false;

    final adminRefreshToken = await _readValue(_adminRefreshTokenKey);
    await saveAccessToken(adminAccessToken);

    if (adminRefreshToken != null && adminRefreshToken.isNotEmpty) {
      await saveRefreshToken(adminRefreshToken);
    } else {
      await deleteRefreshToken();
    }

    await _deleteValue(_adminAccessTokenKey);
    await _deleteValue(_adminRefreshTokenKey);
    await _deleteValue(_supportSessionActiveKey);
    return true;
  }

  // Clear saved admin credentials when support mode is abandoned
  // and the admin explicitly logs out.
  Future<void> clearPreservedAdminSession() async {
    await _deleteValue(_adminAccessTokenKey);
    await _deleteValue(_adminRefreshTokenKey);
    await _deleteValue(_supportSessionActiveKey);
  }
}

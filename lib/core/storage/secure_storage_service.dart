import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  SecureStorageService();

  static const String _accessTokenKey = 'access_token';
  static const String _businessBrandColorPrefix = 'business_brand_color_';

  static const String _refreshTokenKey = 'refresh_token';

  static const String _adminAccessTokenKey =
      'support_admin_access_token';

  static const String _adminRefreshTokenKey =
      'support_admin_refresh_token';

  static const String _supportSessionActiveKey =
      'support_session_active';

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<void> saveAccessToken(String token) async {
    await _storage.write(
      key: _accessTokenKey,
      value: token,
    );
  }

  Future<String?> getAccessToken() async {
    return _storage.read(
      key: _accessTokenKey,
    );
  }

  Future<void> deleteAccessToken() async {
    await _storage.delete(
      key: _accessTokenKey,
    );
  }

  Future<void> saveBusinessBrandColor({
    required String businessId,
    required String colorValue,
  }) async {
    await _storage.write(
      key: '$_businessBrandColorPrefix$businessId',
      value: colorValue,
    );
  }

  Future<String?> getBusinessBrandColor(String businessId) {
    return _storage.read(
      key: '$_businessBrandColorPrefix$businessId',
    );
  }

  Future<void> clearAll() async {
    await _storage.deleteAll();
  }


  Future<void> saveRefreshToken(String token) async {
    await _storage.write(
      key: _refreshTokenKey,
      value: token,
    );
  }

  Future<String?> getRefreshToken() {
    return _storage.read(key: _refreshTokenKey);
  }

  Future<void> deleteRefreshToken() async {
    await _storage.delete(key: _refreshTokenKey);
  }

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

    // Preserve the admin session first.
    await _storage.write(
      key: _adminAccessTokenKey,
      value: currentAccessToken,
    );

    if (currentRefreshToken != null &&
        currentRefreshToken.isNotEmpty) {
      await _storage.write(
        key: _adminRefreshTokenKey,
        value: currentRefreshToken,
      );
    } else {
      await _storage.delete(key: _adminRefreshTokenKey);
    }

    try {
      // Do not let the business session use the admin refresh token.
      await deleteRefreshToken();
      await saveAccessToken(businessAccessToken);

      // Set the flag last, after switching the active access token.
      await _storage.write(
        key: _supportSessionActiveKey,
        value: 'true',
      );
    } catch (_) {
      // Roll back to the original admin credentials on failure.
      await saveAccessToken(currentAccessToken);

      if (currentRefreshToken != null &&
          currentRefreshToken.isNotEmpty) {
        await saveRefreshToken(currentRefreshToken);
      } else {
        await deleteRefreshToken();
      }

      await clearPreservedAdminSession();
      rethrow;
    }
  }

  Future<bool> isBusinessSupportSessionActive() async {
    return await _storage.read(
      key: _supportSessionActiveKey,
    ) ==
        'true';
  }

// Restore the original admin session.
  Future<bool> restoreAdminSession() async {
    if (!await isBusinessSupportSessionActive()) {
      return false;
    }

    final adminAccessToken = await _storage.read(
      key: _adminAccessTokenKey,
    );

    if (adminAccessToken == null || adminAccessToken.isEmpty) {
      return false;
    }

    final adminRefreshToken = await _storage.read(
      key: _adminRefreshTokenKey,
    );

    await saveAccessToken(adminAccessToken);

    if (adminRefreshToken != null &&
        adminRefreshToken.isNotEmpty) {
      await saveRefreshToken(adminRefreshToken);
    } else {
      await deleteRefreshToken();
    }

    await _storage.delete(key: _adminAccessTokenKey);
    await _storage.delete(key: _adminRefreshTokenKey);
    await _storage.delete(key: _supportSessionActiveKey);

    return true;
  }

// Clear saved admin credentials when support mode is abandoned
// and the admin explicitly logs out.
  Future<void> clearPreservedAdminSession() async {
    await _storage.delete(key: _adminAccessTokenKey);
    await _storage.delete(key: _adminRefreshTokenKey);
    await _storage.delete(key: _supportSessionActiveKey);
  }




}

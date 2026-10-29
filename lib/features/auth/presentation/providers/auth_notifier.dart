import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jwt_decoder/jwt_decoder.dart';

import '../../../../core/providers/app_providers.dart';
import '../../../business/presentation/providers/business_notifier.dart';
import '../../../qr/presentation/providers/qr_notifier.dart';
import '../../../auth/data/models/login_request.dart';
import '../../../auth/data/models/register_request.dart';
import '../../data/models/user_role.dart';
import 'auth_state.dart';

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    return const AuthState();
  }


  Future<void> initialize() async {
    // Restore a previously saved session at startup on every platform.
    state = const AuthState(status: AuthStatus.loading);

    final storage = ref.read(secureStorageProvider);
    try {
      final isSupportSession =
          await storage.isBusinessSupportSessionActive();
      var token = await storage.getAccessToken();

      // Support/impersonation tokens intentionally do not have a business
      // refresh token. Do not replace them with the preserved admin session.
      if (!isSupportSession) {
        var tokenNeedsRefresh = token == null || token.trim().isEmpty;
        if (!tokenNeedsRefresh) {
          try {
            tokenNeedsRefresh = JwtDecoder.isExpired(token!);
          } catch (_) {
            tokenNeedsRefresh = true;
          }
        }

        if (tokenNeedsRefresh) {
          token = await ref.read(apiClientProvider).refreshAccessToken();
        }
      }

      if (token == null || token.trim().isEmpty) {
        await storage.deleteAccessToken();
        await storage.deleteRefreshToken();
        state = const AuthState(
          status: AuthStatus.unauthenticated,
          role: UserRole.unknown,
          isSupportSession: false,
        );
        return;
      }

      final role = _extractRole(token);
      if (role == UserRole.unknown) {
        state = const AuthState(
          status: AuthStatus.unauthenticated,
          role: UserRole.unknown,
          isSupportSession: false,
        );
        return;
      }

      state = AuthState(
        status: AuthStatus.authenticated,
        role: role,
        isSupportSession: isSupportSession,
      );

      debugPrint(
        'AUTH INITIALIZED: role=$role, '
        'supportSession=$isSupportSession',
      );
    } catch (e) {
      state = const AuthState(
        status: AuthStatus.unauthenticated,
        role: UserRole.unknown,
        isSupportSession: false,
      );
      debugPrint('AUTH INITIALIZE FAILED: $e');
    }
  }

  Future<void> login({
    required String identifier,
    required String password,
  }) async {
    state = const AuthState(
      status: AuthStatus.loading,
    );

    try {
      final repository =
      ref.read(authRepositoryProvider);

      final storage =
      ref.read(secureStorageProvider);

      final response =
      await repository.login(
        LoginRequest(
          identifier: identifier.trim(),
          password: password,
        ),
      );

      final role =
      _extractRole(response.accessToken);

      await storage.saveAccessToken(
        response.accessToken,
      );

      await storage.saveRefreshToken(
        response.refreshToken,
      );

      state = AuthState(
        status: AuthStatus.authenticated,
        userEmail: identifier.trim(),
        role: role,
      );

      debugPrint(
        'LOGIN SUCCESS: identifier=${identifier.trim()} role=$role',
      );
    } catch (e) {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage: _cleanErrorMessage(e),
      );

      debugPrint(
        'LOGIN FAILED: $e',
      );
    }
  }

  Future<bool> register({
    required String fullName,
    String? email,
    required String mobile,
    required String password,
    required String adminPin,
  }) async {
    state = const AuthState(
      status: AuthStatus.loading,
    );

    try {
      final repository =
      ref.read(authRepositoryProvider);

      await repository.register(
        RegisterRequest(
          fullName: fullName.trim(),
          email: email?.trim().isEmpty == true
              ? null
              : email?.trim(),
          mobile: mobile.trim(),
          password: password,
          adminPin: adminPin.trim().toUpperCase(),
        ),
      );

      state = const AuthState(
        status:
        AuthStatus.unauthenticated,
      );

      return true;
    } catch (e) {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage:
        _cleanErrorMessage(e),
      );

      return false;
    }
  }

  Future<void> logout() async {
    final storage = ref.read(secureStorageProvider);

    await storage.deleteAccessToken();
    await storage.deleteRefreshToken();
    await storage.clearPreservedAdminSession();

    // Do not let a different account inherit cached data from the previous owner.
    ref.invalidate(businessNotifierProvider);
    ref.invalidate(qrNotifierProvider);

    state = const AuthState(
      status: AuthStatus.unauthenticated,
      role: UserRole.unknown,
    );

    debugPrint('LOGOUT COMPLETE');
  }

  UserRole _extractRole(
      String token,
      ) {
    try {
      final decoded =
      JwtDecoder.decode(token);

      final role =
      decoded['role'];

      if (role is String) {
        return UserRole.fromString(role);
      }
    } catch (e) {
      debugPrint(
        'ROLE EXTRACTION FAILED: $e',
      );
    }

    return UserRole.unknown;
  }

  void clearError() {
    state = state.copyWith(
      status:
      AuthStatus.unauthenticated,
      clearError: true,
      role: UserRole.unknown,
    );
  }

  String _cleanErrorMessage(
      Object error,
      ) {
    final message =
    error.toString();

    if (message.startsWith(
      'Exception: ',
    )) {
      return message.substring(
        'Exception: '.length,
      );
    }

    return message;
  }

  Future<bool> resendVerificationEmail({
    required String email,
  }) async {
    state = const AuthState(
      status: AuthStatus.loading,
    );

    try {
      final repository =
      ref.read(
        authRepositoryProvider,
      );

      await repository
          .resendVerificationEmail(
        email.trim(),
      );

      state = const AuthState(
        status:
        AuthStatus.unauthenticated,
      );

      return true;
    } catch (e) {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage:
        _cleanErrorMessage(e),
      );

      return false;
    }
  }

  Future<bool> forgotPassword({
    required String email,
  }) async {
    state = const AuthState(
      status: AuthStatus.loading,
    );

    try {
      final repository =
      ref.read(
        authRepositoryProvider,
      );

      await repository.forgotPassword(
        email.trim(),
      );

      state = const AuthState(
        status:
        AuthStatus.unauthenticated,
      );

      return true;
    } catch (e) {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage:
        _cleanErrorMessage(e),
      );

      return false;
    }
  }

  Future<bool> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    state = const AuthState(
      status: AuthStatus.loading,
    );

    try {
      final repository =
      ref.read(
        authRepositoryProvider,
      );

      await repository.resetPassword(
        token: token,
        newPassword: newPassword,
      );

      state = const AuthState(
        status:
        AuthStatus.unauthenticated,
      );

      return true;
    } catch (e) {
      state = AuthState(
        status: AuthStatus.error,
        errorMessage:
        _cleanErrorMessage(e),
      );

      return false;
    }
  }
  Future<bool> exitBusinessSupportSession() async {
    final storage = ref.read(secureStorageProvider);

    try {
      final restored = await storage.restoreAdminSession();

      if (!restored) {
        state = const AuthState(
          status: AuthStatus.unauthenticated,
        );
        return false;
      }

      await initialize();

      return state.status == AuthStatus.authenticated &&
          state.isAdmin;
    } catch (e) {
      debugPrint('EXIT SUPPORT SESSION FAILED: $e');

      state = const AuthState(
        status: AuthStatus.unauthenticated,
      );

      return false;
    }
  }

  Future<bool> enterBusinessSupportSession({
    required String businessAccessToken,
  }) async {
    final storage = ref.read(secureStorageProvider);

    try {
      // Only an authenticated admin can start this flow.
      if (state.status != AuthStatus.authenticated ||
          !state.isAdmin) {
        return false;
      }

      final role = _extractRole(businessAccessToken);

      // Never accept an admin or unknown-role token here.
      if (role != UserRole.businessOwner) {
        state = state.copyWith(
          errorMessage: 'Invalid business-owner session token.',
        );
        return false;
      }

      await storage.beginBusinessSupportSession(
        businessAccessToken: businessAccessToken,
      );

      // Trigger GoRouter's auth-state refresh.
      state = AuthState(
        status: AuthStatus.authenticated,
        role: role,
      );

      debugPrint('Entered business support session.');
      return true;
    } catch (e) {
      debugPrint('ENTER SUPPORT SESSION FAILED: $e');

      state = state.copyWith(
        errorMessage: _cleanErrorMessage(e),
      );

      return false;
    }
  }

}

final authNotifierProvider =
NotifierProvider<
    AuthNotifier,
    AuthState>(
  AuthNotifier.new,
);
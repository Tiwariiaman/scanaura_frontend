import 'package:dio/dio.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/network/api_client.dart';
import 'models/login_request.dart';
import 'models/login_response.dart';
import 'models/register_request.dart';
import 'models/register_response.dart';

class AuthRepository {
  AuthRepository({
    required this._apiClient,
  });

  final ApiClient _apiClient;

  Future<RegisterResponse> register(
      RegisterRequest request,
      ) async {
    try {
      final response = await _apiClient.post<Map<String, dynamic>>(
        ApiConstants.authRegister,
        data: request.toJson(),
      );

      final responseData = response.data;

      if (responseData == null) {
        throw Exception('Empty response from server.');
      }

      final data = responseData['data'];

      if (data is! Map<String, dynamic>) {
        throw Exception(
          responseData['message'] ?? 'Registration failed.',
        );
      }

      return RegisterResponse.fromJson(data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<LoginResponse> login(LoginRequest request) async {
    try {
      final response = await _apiClient.post<Map<String, dynamic>>(
        ApiConstants.authLogin,
        data: request.toJson(),
      );
      final responseData = response.data;
      if (responseData == null) {
        throw Exception('Empty response from server.');
      }

      final data = responseData['data'];

      if (data is! Map<String, dynamic>) {
        throw Exception(
          responseData['message'] ?? 'Login failed.',
        );
      }

      return LoginResponse.fromJson(data);
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }


  Exception _handleError(DioException error) {
    final statusCode = error.response?.statusCode;
    final responseData = error.response?.data;

    if (responseData is Map) {
      final candidates = [
        responseData['message'],
        responseData['error'],
        if (responseData['data'] is Map)
          responseData['data']['message'],
      ];

      for (final candidate in candidates) {
        if (candidate is String && candidate.trim().isNotEmpty) {
          return Exception(candidate.trim());
        }
      }
    }

    if (statusCode == 401) {
      return Exception('Invalid email or password.');
    }

    if (statusCode == 403) {
      return Exception('EMAIL_NOT_VERIFIED');
    }

    if (statusCode == 409) {
      return Exception(
        'An account with these details already exists.',
      );
    }

    if (error.type == DioExceptionType.connectionError) {
      return Exception(
        'Unable to connect to ScanAura server.',
      );
    }

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return Exception(
        'Request timed out. Please try again.',
      );
    }

    return Exception(
      'Something went wrong. Please try again.',
    );
  }


  Future<void> resendVerificationEmail(
      String email,
      ) async {
    try {
      await _apiClient.post<Map<String, dynamic>>(
        '/api/v1/auth/resend-verification',
        data: {
          'email': email.trim(),
        },
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> forgotPassword(
      String email,
      ) async {
    try {
      await _apiClient.post<Map<String, dynamic>>(
        '/api/v1/auth/forgot-password',
        data: {
          'email': email.trim(),
        },
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

  Future<void> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    try {
      await _apiClient.post<Map<String, dynamic>>(
        '/api/v1/auth/reset-password',
        data: {
          'token': token,
          'newPassword': newPassword,
        },
      );
    } on DioException catch (e) {
      throw _handleError(e);
    }
  }

}
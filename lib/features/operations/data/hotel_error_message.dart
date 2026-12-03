import 'package:dio/dio.dart';

String hotelErrorMessage(
    Object error, {
      String fallback = 'Something went wrong. Please try again.',
    }) {
  if (error is DioException) {
    final response = error.response;
    final data = response?.data;

    // Extract the actual message returned by Spring Boot.
    if (data is Map) {
      for (final key in [
        'message',
        'error',
        'detail',
        'description',
        'errorMessage',
      ]) {
        final value = data[key];

        if (value != null && value.toString().trim().isNotEmpty) {
          return value.toString().trim();
        }
      }

      // Handle validation errors.
      final errors = data['errors'];

      if (errors is List && errors.isNotEmpty) {
        return errors.map((e) => e.toString()).join('\n');
      }

      if (errors is Map && errors.isNotEmpty) {
        return errors.entries
            .map((e) => '${e.key}: ${e.value}')
            .join('\n');
      }
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'Request timed out. Please check your internet connection and try again.';

      case DioExceptionType.connectionError:
        return 'Unable to connect to the server. Please check your internet connection.';

      case DioExceptionType.cancel:
        return 'Request was cancelled.';

      case DioExceptionType.badCertificate:
        return 'Secure server connection failed. Please try again later.';

      case DioExceptionType.badResponse:
        switch (response?.statusCode) {
          case 400:
            return 'Invalid request. Please check the details and try again.';
          case 401:
            return 'Your session has expired. Please log in again.';
          case 403:
            return 'You do not have permission to perform this action.';
          case 404:
            return 'The requested booking or record was not found.';
          case 409:
            return 'This action cannot be completed because the current booking or payment status has changed.';
          case 422:
            return 'Some information is invalid. Please check and try again.';
          case 429:
            return 'Too many requests. Please wait and try again.';
          case 500:
          case 502:
          case 503:
          case 504:
            return 'Server is temporarily unavailable. Please try again later.';
          default:
            return fallback;
        }

      case DioExceptionType.unknown:
        return 'A network error occurred. Please try again.';
      case DioExceptionType.transformTimeout:
        // TODO: Handle this case.
        throw UnimplementedError();
    }
  }

  return fallback;
}
import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import 'order_models.dart';
import 'order_dashboard_summary.dart';

class OrderRepository {
  OrderRepository(this._api);

  final ApiClient _api;

  Future<OrderDashboardSummary> dashboard() async {
    try {
      final response = await _api.get<Map<String, dynamic>>('/api/v1/orders/dashboard');
      final data = response.data?['data'];
      if (data is! Map) {
        throw Exception(response.data?['message']?.toString() ?? 'Unable to load order summary.');
      }
      return OrderDashboardSummary.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (error) {
      final body = error.response?.data;
      final message = body is Map ? (body['message'] ?? body['error'])?.toString() : null;
      final status = error.response?.statusCode;
      if (status == 400) throw Exception(message ?? 'The order summary request is invalid.');
      if (status == 401) throw Exception('Your session has expired. Please sign in again.');
      if (status == 403) throw Exception(message ?? 'Order analytics are not included in your current plan.');
      if (status == 404) throw Exception(message ?? 'Order dashboard endpoint was not found.');
      if (status == 409) throw Exception(message ?? 'The order summary conflicts with current data. Refresh and try again.');
      if (status != null && status >= 500) throw Exception('ScanAura server is temporarily unavailable. Please try again.');
      if (error.type == DioExceptionType.connectionError || error.type == DioExceptionType.connectionTimeout || error.type == DioExceptionType.receiveTimeout) {
        throw Exception('Unable to connect to ScanAura. Check your connection and retry.');
      }
      throw Exception(message ?? 'Unable to load order summary.');
    }
  }

  Future<PlacedOrder> place({
    required String qrCode,
    required String customerName,
    required String phone,
    required OrderFulfilment fulfilment,
    required OrderPaymentMethod payment,
    required List<OrderCartLine> items,
    String? tableNumber,
    String? roomNumber,
    String? address,
    String? note,
    String? email,
  }) async {
    final payload = <String, dynamic>{
      'customerName': customerName,
      'customerPhone': phone,
      'customerEmail': email,
      'fulfilmentType': fulfilment.apiValue,
      'paymentMethod': payment.apiValue,
      'tableNumber': tableNumber,
      'roomNumber': roomNumber,
      'deliveryAddress': address,
      'customerNote': note,
      'items': items.map((item) => item.toRequest()).toList(),
    };

    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/api/public/q/${Uri.encodeComponent(qrCode.trim())}/orders',
        data: payload,
      );
      final data = response.data?['data'];
      if (data is! Map<String, dynamic>) {
        throw Exception(
          response.data?['message']?.toString() ?? 'Unable to place order.',
        );
      }
      return PlacedOrder.fromJson(data);
    } on DioException catch (error) {
      throw Exception(_readableApiError(error, operation: 'place order'));
    }
  }

  Future<Map<String, dynamic>> startOnlinePayment({required String qrCode, required String orderId, required String phone}) async {
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/api/public/q/${Uri.encodeComponent(qrCode.trim())}/orders/$orderId/online-payment',
        data: {'customerPhone': phone},
      );
      final data = response.data?['data'];
      if (data is! Map) throw Exception(response.data?['message']?.toString() ?? 'Unable to start online payment.');
      return Map<String, dynamic>.from(data);
    } on DioException catch (error) { throw Exception(_readableApiError(error, operation: 'start online payment')); }
  }

  Future<Map<String, dynamic>> onlinePaymentStatus({required String qrCode, required String orderId, required String phone}) async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/api/public/q/${Uri.encodeComponent(qrCode.trim())}/orders/$orderId/online-payment',
        queryParameters: {'customerPhone': phone},
      );
      final data = response.data?['data'];
      if (data is! Map) throw Exception(response.data?['message']?.toString() ?? 'Unable to fetch payment status.');
      return Map<String, dynamic>.from(data);
    } on DioException catch (error) { throw Exception(_readableApiError(error, operation: 'check online payment')); }
  }

  Future<PlacedOrder> lookup({
    required String qrCode,
    required String orderNumber,
    required String phone,
  }) async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/api/public/q/${Uri.encodeComponent(qrCode.trim())}/orders/track',
        queryParameters: {
          'orderNumber': orderNumber,
          'phone': phone,
        },
      );
      final data = response.data?['data'];
      if (data is! Map<String, dynamic>) {
        throw Exception('Order not found.');
      }
      return PlacedOrder.fromJson(data);
    } on DioException catch (error) {
      throw Exception(_readableApiError(error, operation: 'track order'));
    }
  }

  String _readableApiError(
    DioException error, {
    required String operation,
  }) {
    final body = error.response?.data;
    if (body is Map) {
      final message = body['message']?.toString().trim();
      if (message != null && message.isNotEmpty) return message;
      final errorMessage = body['error']?.toString().trim();
      if (errorMessage != null && errorMessage.isNotEmpty) {
        return errorMessage;
      }
    }

    final status = error.response?.statusCode;
    if (status == 400) return 'The payment request was invalid. Please review the order and try again.';
    if (status == 401) return 'Your session or payment credentials expired. Please try again.';
    if (status == 403) return 'This payment action is not permitted.';
    if (status == 409) return 'A payment attempt already exists or the order amount changed. Refresh the order before retrying.';
    if (status == 429) return 'Too many attempts. Please wait before trying again.';
    if (status == 503) return 'Online payments are temporarily unavailable. Choose another method or try later.';
    if (status == 404) {
      return 'The server returned 404 while trying to $operation. '
          'Request: ${error.requestOptions.uri}. '
          'Check that the locally running backend contains the ordering '
          'controller and that this QR code belongs to an active business.';
    }
    if (status != null) {
      return 'Unable to $operation (HTTP $status). '
          '${error.message ?? 'Please check the backend logs.'}';
    }
    return 'Unable to $operation. '
        '${error.message ?? 'Check that the backend is running and reachable.'}';
  }
}

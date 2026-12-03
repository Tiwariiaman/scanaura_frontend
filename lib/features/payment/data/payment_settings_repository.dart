import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import 'payment_settings.dart';

class PaymentSettingsRepository {
  PaymentSettingsRepository(this.api);
  final ApiClient api;

  Future<Map<String, dynamic>> getUpiGatewayStatus() async {
    final response = await api.get<Map<String, dynamic>>('/api/v1/business/payment-settings/upi-gateway');
    final data = response.data?['data'];
    if (data is! Map) throw Exception(response.data?['message']?.toString() ?? 'Unable to load UPI gateway status.');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> saveUpiGatewayCredentials({required String merchantId, required String merchantApiKey, required String webhookSecret}) async {
    try {
      final response = await api.put<Map<String, dynamic>>(
        '/api/v1/business/payment-settings/upi-gateway',
        data: {'merchantId': merchantId.trim(), 'merchantApiKey': merchantApiKey.trim(), 'webhookSecret': webhookSecret.trim()},
      );
      final data = response.data?['data'];
      if (data is! Map) throw Exception(response.data?['message']?.toString() ?? 'Unable to save UPI credentials.');
      return Map<String, dynamic>.from(data);
    } on DioException catch (error) {
      final body = error.response?.data;
      if (body is Map && (body['message'] ?? body['error']) != null) throw Exception((body['message'] ?? body['error']).toString());
      final code = error.response?.statusCode;
      if (code == 400) throw Exception('Invalid merchant credentials. Check the values and try again.');
      if (code == 401 || code == 403) throw Exception('You are not authorised to change this business payment configuration.');
      if (code == 409) throw Exception('The credential configuration conflicts with an existing request. Refresh and retry.');
      throw Exception('Unable to save UPI credentials${code == null ? '' : ' (HTTP $code)'}.');
    }
  }

  Future<PaymentSettings> getSettings() async {
    final response = await api.get<Map<String, dynamic>>('/api/v1/business/payment-settings');
    final data = response.data?['data'];
    if (data is! Map) throw Exception(response.data?['message']?.toString() ?? 'Unable to load payment settings.');
    return PaymentSettings.fromJson(Map<String, dynamic>.from(data));
  }

  Future<PaymentSettings> saveSettings(PaymentSettings settings) async {
    final response = await api.put<Map<String, dynamic>>(
      '/api/v1/business/payment-settings',
      data: {'options': settings.options.map((e) => e.toJson()).toList()},
    );
    final data = response.data?['data'];
    if (data is! Map) throw Exception(response.data?['message']?.toString() ?? 'Unable to save payment settings.');
    return PaymentSettings.fromJson(Map<String, dynamic>.from(data));
  }
}

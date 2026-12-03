import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';

class OperationsRepository {
  OperationsRepository(this.api);
  final ApiClient api;

  Future<List<dynamic>> publicServices(String qrCode) async => _list(await api.get('/api/public/q/$qrCode/services'));
  Future<List<dynamic>> publicServicePackages(String qrCode) async => _list(await api.get('/api/public/q/$qrCode/service-packages'));
  Future<Map<String, dynamic>> orderDashboard() async => _data(await api.get('/api/v1/orders/dashboard'));
  /// Updates an order status. A successful HTTP response is enough; callers
  /// refresh the dashboard separately and must not treat an empty/non-map
  /// response body as a failed mutation. Dio still throws for non-2xx status.
  Future<void> updateOrderStatus(String id, String status, {String? note}) async {
    await api.patch('/api/v1/orders/$id/status', data: {'status': status, 'note': note});
  }
  Future<List<dynamic>> queue() async => _list(await api.get('/api/v1/queue'));
  Future<Map<String, dynamic>> callNext() async => _data(await api.post('/api/v1/queue/next'));
  Future<Map<String, dynamic>> createQueueToken(Map<String, dynamic> body) async => _data(await api.post('/api/v1/queue', data: body));
  Future<Map<String, dynamic>> updateQueue(String id, String status) async => _data(await api.patch('/api/v1/queue/$id/status', data: {'status': status}));
  Future<List<dynamic>> appointments({String? date}) async => _list(await api.get('/api/v1/appointments', queryParameters: date == null ? null : {'date': date}));
  Future<List<dynamic>> appointmentSettings() async => _list(await api.get('/api/v1/appointments/settings'));
  Future<void> saveAppointmentSettings(Map<String, dynamic> body) async { await api.put('/api/v1/appointments/settings', data: body); }
  Future<Map<String, dynamic>> updateAppointment(String id, String status, {String? note}) async => _data(await api.patch('/api/v1/appointments/$id/status', data: {'status': status, 'ownerNote': note}));
  Future<Map<String, dynamic>> rescheduleAppointment(String id, Map<String, dynamic> body) async => _data(await api.patch('/api/v1/appointments/$id/reschedule', data: body));
  Future<List<dynamic>> publicSlots(String qr, String serviceId, String date) async => _list(await api.get('/api/public/q/$qr/appointments/slots', queryParameters: {'serviceId': serviceId, 'date': date}));
  Future<Map<String, dynamic>> requestAppointment(String qr, Map<String, dynamic> body) async => _data(await api.post('/api/public/q/$qr/appointments', data: body));
  Future<Map<String, dynamic>> publicQueue(String qr, Map<String, dynamic> body) async => _data(await api.post('/api/public/q/$qr/queue', data: body));
  Future<Map<String, dynamic>> trackOrder(String qrCode, String orderNumber, String phone) async => _data(await api.get('/api/public/q/$qrCode/orders/track', queryParameters: {'orderNumber': orderNumber, 'phone': phone}));
  Future<Map<String, dynamic>> trackAppointment(String qrCode, String appointmentId, String phone) async => _data(await api.get('/api/public/q/$qrCode/appointments/track', queryParameters: {'appointmentId': appointmentId, 'phone': phone}));
  Future<Map<String, dynamic>> trackQueue(String qrCode, String trackingCode, String phone) async => _data(await api.get('/api/public/q/$qrCode/queue/track', queryParameters: {'trackingCode': trackingCode, 'phone': phone}));

  Map<String, dynamic> _data(Response response) {
    final body = response.data;
    if (body is Map && body['data'] is Map) return Map<String, dynamic>.from(body['data'] as Map);
    throw Exception(body is Map ? (body['message'] ?? 'Invalid server response.') : 'Invalid server response.');
  }
  List<dynamic> _list(Response response) {
    final body = response.data;
    if (body is Map && body['data'] is List) return List<dynamic>.from(body['data'] as List);
    throw Exception(body is Map ? (body['message'] ?? 'Invalid server response.') : 'Invalid server response.');
  }
}

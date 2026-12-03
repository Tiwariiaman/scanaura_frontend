import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import 'hotel_models.dart';

class HotelRepository {
  final ApiClient api;
  HotelRepository(this.api);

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

  Future<List<HotelRoom>> rooms() async => _list(await api.get('/api/v1/hotel/rooms')).whereType<Map>().map((e) => HotelRoom.fromJson(Map<String, dynamic>.from(e))).toList(growable: false);
  Future<List<HotelRoomType>> ownerRoomTypes() async => _list(await api.get('/api/v1/hotel/room-types')).whereType<Map>().map((e) => HotelRoomType.fromJson(Map<String, dynamic>.from(e))).toList(growable: false);
  Future<List<HotelReservation>> reservations() async => _list(await api.get('/api/v1/hotel/reservations')).whereType<Map>().map((e) => HotelReservation.fromJson(Map<String, dynamic>.from(e))).toList(growable: false);
  Future<List<Map<String, dynamic>>> checkoutRequests() async => _list(await api.get('/api/v1/hotel/checkout-requests')).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(growable: false);
  Future<HotelSettings> settings() async => HotelSettings.fromJson(_data(await api.get('/api/v1/hotel/settings')));
  Future<void> saveSettings(HotelSettings value) async { await api.put('/api/v1/hotel/settings', data: {'checkInTime': value.checkInTime, 'checkOutTime': value.checkOutTime, 'requireGuestDocuments': value.requireGuestDocuments, 'earlyCheckInGraceMinutes': value.earlyCheckInGraceMinutes, 'lateCheckOutGraceMinutes': value.lateCheckOutGraceMinutes}); }

  Future<void> createRoomType(Map<String, dynamic> body) async { await api.post('/api/v1/hotel/room-types', data: body); }
  Future<void> createPhysicalRooms({required List<String> roomNumbers, required String roomTypeId, String? floor}) async { await api.post('/api/v1/hotel/physical-rooms/bulk', data: {'roomNumbers': roomNumbers, 'roomTypeId': roomTypeId, 'floor': floor}); }
  Future<void> markRoomClean(String id) async { await api.patch('/api/v1/hotel/rooms/$id/cleaned'); }
  Future<void> assignAndApprove(String reservationId, String roomId, {String? note}) async { await api.post('/api/v1/hotel/reservations/$reservationId/assign-and-approve', data: {'roomId': roomId, 'note': note}); }
  Future<void> reject(String id, {String? note}) async { await api.post('/api/v1/hotel/reservations/$id/reject', data: {'note': note}); }
  Future<void> checkIn(String id) async { await api.post('/api/v1/hotel/reservations/$id/check-in'); }
  Future<void> checkOut(String guestId) async { await api.post('/api/v1/hotel/guests/$guestId/check-out'); }
  Future<void> approveCheckout(String id, {String? note}) async { await api.post('/api/v1/hotel/checkout-requests/$id/approve', data: {'note': note}); }
  Future<void> rejectCheckout(String id, {String? note}) async { await api.post('/api/v1/hotel/checkout-requests/$id/reject', data: {'note': note}); }

  Future<List<HotelRoomType>> publicRoomTypes(String slug, {DateTime? checkIn, DateTime? checkOut}) async {
    final query = <String, dynamic>{};
    if (checkIn != null && checkOut != null) {
      String fmt(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      query['checkIn'] = fmt(checkIn); query['checkOut'] = fmt(checkOut);
    }
    return _list(await api.get('/api/public/hotels/$slug/room-types', queryParameters: query)).whereType<Map>().map((e) => HotelRoomType.fromJson(Map<String, dynamic>.from(e))).toList(growable: false);
  }
  Future<HotelSettings> publicSettings(String slug) async => HotelSettings.fromJson(_data(await api.get('/api/public/hotels/$slug/settings')));
  Future<HotelReservation> requestReservation(String slug, Map<String, dynamic> body) async => HotelReservation.fromJson(_data(await api.post('/api/public/hotels/$slug/reservations-v2', data: body)));
  Future<void> uploadGuestDocument({required String slug, required String reservationId, required String guestId, required String phone, required List<int> bytes, required String fileName}) async {
    final data = FormData.fromMap({'phone': phone, 'file': MultipartFile.fromBytes(bytes, filename: fileName)});
    await api.dio.post('/api/public/hotels/$slug/reservations/$reservationId/guests/$guestId/documents', data: data, options: Options(contentType: 'multipart/form-data'));
  }
  Future<Map<String, dynamic>> track({required String slug, required String reservationId, required String phone}) async => _data(await api.get('/api/public/hotels/$slug/reservations/track', queryParameters: {'reservationId': reservationId, 'phone': phone}));
  Future<void> choosePayment({required String slug, required String reservationId, required String phone, required String paymentMethod}) async { await api.post('/api/public/hotels/$slug/reservations/$reservationId/payment-method', queryParameters: {'phone': phone}, data: {'paymentMethod': paymentMethod}); }
  Future<List<Map<String, dynamic>>> reservationDocuments(String reservationId) async => _list(await api.get('/api/v1/hotel/reservations/$reservationId/documents')).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(growable: false);
  Future<({Uint8List bytes, String contentType})> guestDocument(String documentId) async {
    final response = await api.dio.get<List<int>>('/api/v1/hotel/guest-documents/$documentId', options: Options(responseType: ResponseType.bytes));
    return (bytes: Uint8List.fromList(response.data ?? const <int>[]), contentType: response.headers.value(Headers.contentTypeHeader) ?? 'application/octet-stream');
  }
  Future<void> requestCheckout({required String slug, required String reservationId, required String phone}) async { await api.post('/api/public/hotels/$slug/reservations/$reservationId/checkout-request', queryParameters: {'phone': phone}); }

  Future<List<Map<String, dynamic>>> activeGuests() async => _list(await api.get('/api/v1/hotel/guests')).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList(growable: false);
  Future<Map<String, dynamic>> folio(String guestId) async => _data(await api.get('/api/v1/hotel/guests/$guestId/folio'));
  Future<void> addFolioCharge(String guestId, {required String description, required double amount, String? referenceType}) async {
    await api.post('/api/v1/hotel/guests/$guestId/folio', data: {'description': description, 'amount': amount, 'referenceType': referenceType});
  }
  Future<void> recordFolioPayment(String guestId, {required double amount, required String method, String? reference}) async {
    await api.post('/api/v1/hotel/guests/$guestId/folio/payments', data: {'amount': amount, 'paymentMethod': method, 'reference': reference});
  }

}

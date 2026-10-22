import 'package:dio/dio.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/network/api_client.dart';

class ScratchCardApiService {
  final ApiClient apiClient;

  const ScratchCardApiService({required this.apiClient});

  Future<Map<String, dynamic>> getSettings() async {
    final response = await apiClient.get<dynamic>(ApiConstants.scratchSettings);
    return _dataMap(response.data, 'Unable to load Scratch Card settings.');
  }

  Future<Map<String, dynamic>> saveSettings({
    required String name,
    required bool enabled,
    required List<String> rewards,
  }) async {
    final response = await apiClient.put<dynamic>(
      ApiConstants.scratchSettings,
      data: {
        'name': name.trim(),
        'enabled': enabled,
        'rewards': rewards.map((name) => {'name': name}).toList(),
      },
    );
    return _dataMap(response.data, 'Unable to save Scratch Card settings.');
  }

  Future<List<Map<String, dynamic>>> getPlays() async {
    final response = await apiClient.get<dynamic>(ApiConstants.scratchPlays);
    final body = _map(response.data);
    if (body['success'] == false) {
      throw Exception(body['message']?.toString() ?? 'Unable to load Scratch Card reports.');
    }
    final data = body['data'];
    if (data is! List) return [];
    return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> redeem(String playId) async {
    final response = await apiClient.post<dynamic>(
      ApiConstants.scratchRedeem,
      data: {'playId': playId},
    );
    return _dataMap(response.data, 'Unable to redeem coupon.');
  }

  Future<Map<String, dynamic>> getPublicStatus(String businessId) async {
    final response = await apiClient.get<dynamic>(
      ApiConstants.publicScratch,
      queryParameters: {'businessId': businessId},
    );
    return _dataMap(response.data, 'Unable to load Scratch Card.');
  }

  Future<Map<String, dynamic>> play({
    required String businessId,
    required String customerName,
    required String mobileNumber,
  }) async {
    final response = await apiClient.post<dynamic>(
      ApiConstants.publicScratchPlay,
      queryParameters: {'businessId': businessId},
      data: {'customerName': customerName.trim(), 'mobileNumber': mobileNumber.trim()},
    );
    return _dataMap(response.data, 'Unable to play Scratch Card.');
  }

  Map<String, dynamic> _dataMap(dynamic response, String fallback) {
    final body = _map(response);
    if (body['success'] == false) {
      throw Exception(body['message']?.toString() ?? fallback);
    }
    final data = body['data'];
    if (data is! Map) throw Exception(fallback);
    return Map<String, dynamic>.from(data);
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }
}

import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';
import 'service_offering.dart';
class ServicesRepository {
 ServicesRepository(this._api); final ApiClient _api;
 Future<List<ServiceOffering>> listMine() async { final r=await _api.get<Map<String,dynamic>>('/api/v1/services'); final d=r.data?['data']; if(d is! List) return []; return d.whereType<Map<String,dynamic>>().map(ServiceOffering.fromJson).toList(); }
 Future<List<ServiceOffering>> listPublic(String qrCode) async { final r=await _api.get<Map<String,dynamic>>('/api/public/q/${Uri.encodeComponent(qrCode)}/services'); final d=r.data?['data']; if(d is! List)return []; return d.whereType<Map<String,dynamic>>().map(ServiceOffering.fromJson).toList(); }
 Future<List<Map<String,dynamic>>> listPublicPackages(String qrCode) async { final r=await _api.get<Map<String,dynamic>>('/api/public/q/${Uri.encodeComponent(qrCode)}/service-packages'); final d=r.data?['data']; if(d is! List)return []; return d.whereType<Map<String,dynamic>>().toList(); }
 Future<ServiceOffering> save(Map<String,dynamic> payload,{String? id}) async { final r=id==null?await _api.post<Map<String,dynamic>>('/api/v1/services',data:payload):await _api.put<Map<String,dynamic>>('/api/v1/services/$id',data:payload); final d=r.data?['data']; if(d is! Map<String,dynamic>)throw Exception('Invalid service response'); return ServiceOffering.fromJson(d); }
 Future<void> delete(String id) async { await _api.delete('/api/v1/services/$id'); }
}

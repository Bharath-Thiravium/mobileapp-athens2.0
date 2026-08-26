import '../core/network/api_client.dart';

class QualityService {
  const QualityService(this.api);
  final ApiClient api;
  Future<List<Map<String,dynamic>>> findings() => _list('/api/v1/quality/observations/');
  Future<List<Map<String,dynamic>>> fixings() => _list('/api/v1/quality/fixings/');
  Future<List<Map<String,dynamic>>> logs() => _list('/api/v1/quality/activity-logs/');
  Future<List<Map<String,dynamic>>> defects() => _list('/api/v1/quality/defects/');
  Future<Map<String,dynamic>> stats() async => Map<String,dynamic>.from(await api.get('/api/v1/quality/observations/dashboard-stats/'));
  Future<void> create(Map<String,dynamic> body) async => api.post('/api/v1/quality/observations/',body:body);
  Future<void> assignFixing(dynamic id, Map<String,dynamic> body) async => api.post('/api/v1/quality/observations/$id/assign-fixing/',body:body);
  Future<void> generateCapa(dynamic id, Map<String,dynamic> body) async => api.post('/api/v1/quality/observations/$id/generate-capa/',body:body);
  Future<void> startRca(dynamic id, String rootCause) async => api.post('/api/v1/quality/observations/$id/start-rca/',body:{'root_cause':rootCause});
  Future<void> createDefect(dynamic id) async => api.post('/api/v1/quality/observations/$id/create-defect/');
  Future<void> transitionFixing(dynamic id, String status) async => api.post('/api/v1/quality/fixings/$id/transition/',body:{'approval_status':status});
  Future<List<Map<String,dynamic>>> _list(String path) async { final data=await api.get(path); final rows=data is List?data:data is Map&&data['results'] is List?data['results'] as List:const[]; return rows.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList(); }
}

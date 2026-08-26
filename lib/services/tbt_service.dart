import '../core/network/api_client.dart';

class TbtService {
  const TbtService(this.api);
  final ApiClient api;

  Future<List<Map<String, dynamic>>> list() => _list('/api/tbt/');

  Future<List<Map<String, dynamic>>> participants() =>
      _list('/api/tbt/participants/search/', query: {'q': ''});

  Future<Map<String, dynamic>> permit(String number) async {
    final d = await api.get('/api/tbt/ptw-details/', query: {'permit_number': number});
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<void> create(Map<String, dynamic> body) async =>
      api.post('/api/tbt/', body: body);

  Future<void> update(dynamic id, Map<String, dynamic> body) async =>
      api.put('/api/tbt/$id/', body: body);

  Future<Map<String, dynamic>> generatePtw(dynamic id) async {
    final d = await api.post('/api/tbt/$id/generate_ptw/');
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  Future<List<Map<String, dynamic>>> _list(String path,
      {Map<String, String>? query}) async {
    final d = await api.get(path, query: query);
    final x = d is List
        ? d
        : d is Map && d['results'] is List
            ? d['results'] as List
            : d is Map && d['participants'] is List
                ? d['participants'] as List
                : const [];
    return x.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
}

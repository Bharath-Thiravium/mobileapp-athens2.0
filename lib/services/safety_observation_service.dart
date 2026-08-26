import '../core/network/api_client.dart';

class SafetyObservationService {
  const SafetyObservationService(this.api);
  final ApiClient api;

  Future<List<Map<String, dynamic>>> observations() async {
    final data = await api.get('/api/safety-observation/');
    final rows = data is List
        ? data
        : data is Map && data['results'] is List
            ? data['results'] as List
            : const [];
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> analyze(List<int> bytes, String filename,
          {String? comment, String? observationId}) async =>
      Map<String, dynamic>.from(await api.multipart(
          comment == null
              ? '/api/safety-observation/analyze-observation-image/'
              : '/api/safety-observation/reanalyze-observation-image/',
          bytes: bytes,
          filename: filename,
          fields: {
            if (comment != null) 'comment': comment,
            if (observationId != null) 'observation_id': observationId,
          }));

  Future<void> create(Map<String, dynamic> body) async =>
      api.post('/api/safety-observation/', body: body);

  /// The safety-observation backend requires the `reason` key even when the
  /// user has not supplied a custom reason (the web app sends an empty value).
  Future<void> delete(Object observationId, {String reason = ''}) async =>
      api.delete('/api/safety-observation/$observationId/',
          body: {'reason': reason});
}

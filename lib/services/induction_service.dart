import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';

class InductionService {
  const InductionService(this.api);
  final ApiClient api;

  Future<List<Map<String, dynamic>>> programs() => _list(ApiConstants.inductionPrograms);

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final data = await api.post(ApiConstants.inductionPrograms, body: body);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> update(dynamic id, Map<String, dynamic> body) async {
    final data = await api.put('${ApiConstants.inductionPrograms}$id/', body: body);
    return Map<String, dynamic>.from(data as Map);
  }

  Future<void> delete(dynamic id) => api.delete('${ApiConstants.inductionPrograms}$id/');

  Future<Map<String, dynamic>> generateQr(dynamic id, int validHours) async {
    final data = await api.post(
      '${ApiConstants.inductionPrograms}$id/generate-qr/',
      body: {'valid_hours': validHours},
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> qrSession(dynamic id) async {
    final data = await api.get('${ApiConstants.inductionPrograms}$id/qr-session/');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<List<Map<String, dynamic>>> participants(dynamic id) =>
      _list('${ApiConstants.inductionPrograms}$id/participants/');

  Future<List<Map<String, dynamic>>> projectUsers() =>
      _list('/api/training/project-users/');

  Future<List<Map<String, dynamic>>> _list(String path) async {
    final data = await api.get(path);
    final rows = data is List
        ? data
        : data is Map && data['results'] is List
            ? data['results'] as List
            : data is Map && data['data'] is List
                ? data['data'] as List
                : const [];
    return rows.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }
}

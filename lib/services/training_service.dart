import '../core/network/api_client.dart';

class TrainingService {
  const TrainingService(this.api);
  final ApiClient api;

  Future<List<Map<String, dynamic>>> trainings() => _list('/api/training/trainings/');
  Future<List<Map<String, dynamic>>> projectUsers() => _list('/api/training/project-users/');
  Future<List<Map<String, dynamic>>> employeeParticipants() =>
      _list('/api/workforce/employees/participants/');
  Future<void> create(Map<String, dynamic> body) async => api.post('/api/training/create/', body: body);
  Future<void> update(dynamic id, Map<String, dynamic> body) async =>
      api.put('/api/training/trainings/$id/', body: body);

  // QR
  Future<Map<String, dynamic>> getQrSession(dynamic id) async {
    final data = await api.get('/api/training/trainings/$id/qr-session/');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> generateQr(dynamic id, int validHours) async {
    final data = await api.post('/api/training/$id/generate-qr/', body: {'valid_hours': validHours});
    return Map<String, dynamic>.from(data as Map);
  }

  // Attendance
  Future<Map<String, dynamic>> liveAttendance(dynamic id) async {
    final data = await api.get('/api/training/trainings/$id/live-count/');
    return Map<String, dynamic>.from(data as Map);
  }

  Future<List<Map<String, dynamic>>> participants(dynamic id) =>
      _list('/api/training/trainings/$id/attendance/');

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

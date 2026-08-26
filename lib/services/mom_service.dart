import '../core/network/api_client.dart';
import '../features/mom/mom_models.dart';

class MomService {
  const MomService(this.api);
  final ApiClient api;

  // List all meetings for current user
  Future<({List<Mom> results, int total})> list({
    String? projectId,
    int page = 1,
    int pageSize = 20,
    String? search,
    String? status,
  }) async {
    // MOM is served by the versioned API. The older `/api/mom/` route is not
    // registered on the deployed backend and returns HTTP 404.
    final raw = await api.get('/api/v1/mom/list/');
    final rows = _rows(raw);
    final normalizedSearch = search?.trim().toLowerCase() ?? '';
    final normalizedStatus = status?.trim().toLowerCase();
    final filteredRows = rows.where((row) {
      final matchesSearch = normalizedSearch.isEmpty ||
          '${row['title'] ?? ''} ${row['agenda'] ?? ''}'
              .toLowerCase()
              .contains(normalizedSearch);
      final matchesStatus = normalizedStatus == null ||
          normalizedStatus.isEmpty ||
          '${row['status'] ?? ''}'.toLowerCase() == normalizedStatus;
      return matchesSearch && matchesStatus;
    }).toList();
    final total = filteredRows.length;
    final start = (page - 1) * pageSize;
    final end = start + pageSize > total ? total : start + pageSize;
    final pageRows = start >= total ? <Map<String, dynamic>>[] : filteredRows.sublist(start, end);
    return (results: pageRows.map(Mom.fromJson).toList(), total: total);
  }

  // Get single meeting details
  Future<Mom> get(int momId) async {
    final raw = await api.get('/api/v1/mom/$momId/');
    return Mom.fromJson(Map<String, dynamic>.from(raw));
  }

  // Get live meeting details
  Future<Mom> getLive(int momId) async {
    final raw = await api.get('/api/v1/mom/$momId/live/');
    return Mom.fromJson(Map<String, dynamic>.from(raw));
  }

  // Get meeting info (basic, no participant check)
  Future<Map<String, dynamic>> getInfo(int momId) async {
    return Map<String, dynamic>.from(await api.get('/api/v1/mom/$momId/info/'));
  }

  // Create new meeting
  Future<Mom> create(Map<String, dynamic> payload) async {
    final raw = await api.post('/api/v1/mom/schedule/', body: payload);
    return Mom.fromJson(Map<String, dynamic>.from(raw));
  }

  // Update meeting
  Future<Mom> update(int momId, Map<String, dynamic> payload) async {
    final raw = await api.put('/api/v1/mom/$momId/', body: payload);
    return Mom.fromJson(Map<String, dynamic>.from(raw));
  }

  // Delete meeting
  Future<void> delete(int momId) async {
    await api.post('/api/v1/mom/$momId/delete/', body: {});
  }

  // Start meeting (SCHEDULED → LIVE)
  Future<Mom> start(int momId) async {
    final raw = await api.post('/api/v1/mom/$momId/start/', body: {});
    return Mom.fromJson(Map<String, dynamic>.from(raw));
  }

  // Complete meeting (LIVE → COMPLETED)
  Future<void> complete(int momId, {
    required String completedAt,
    required int durationMinutes,
  }) async {
    await api.put('/api/v1/mom/$momId/complete/', body: {
      'completed_at': completedAt,
      'duration_minutes': durationMinutes,
    });
  }

  // Update live meeting (points_to_discuss + attendance)
  Future<void> updateLiveAttendance(int momId, {
    required String pointsToDiscuss,
    required List<Map<String, dynamic>> attendance,
  }) async {
    await api.put('/api/v1/mom/$momId/live/attendance/', body: {
      'points_to_discuss': pointsToDiscuss,
      'attendance': attendance,
    });
  }

  // Get participant response status
  Future<ParticipantResponse> getParticipantResponse(int momId, int userId) async {
    final raw = await api.get('/api/v1/mom/$momId/participant/$userId/response/');
    return ParticipantResponse.fromJson(Map<String, dynamic>.from(raw));
  }

  // Submit participant response (accept/reject/pending)
  Future<ParticipantResponse> submitResponse(int momId, int userId, String status) async {
    final raw = await api.post('/api/v1/mom/$momId/participant/$userId/response/', body: {
      'status': status,
    });
    return ParticipantResponse.fromJson(Map<String, dynamic>.from(raw));
  }

  // Get all participants and their responses
  Future<List<ParticipantResponse>> getParticipants(int momId) async {
    final raw = await api.get('/api/v1/mom/$momId/participants/');
    return _rows(raw).map((r) => ParticipantResponse.fromJson(r)).toList();
  }

  // Add participants to live meeting
  Future<Mom> addParticipants(int momId, List<int> participantIds) async {
    final raw = await api.post('/api/v1/mom/$momId/participants/add/', body: {
      'participant_ids': participantIds,
    });
    return Mom.fromJson(Map<String, dynamic>.from(raw));
  }

  // Generate QR code for attendance
  Future<Map<String, dynamic>> generateQR(int momId) async {
    return Map<String, dynamic>.from(await api.get('/api/v1/mom/$momId/qr/'));
  }

  // Mark attendance via QR token
  Future<Map<String, dynamic>> markAttendanceByQR(String token, {
    double? latitude,
    double? longitude,
  }) async {
    return Map<String, dynamic>.from(await api.post('/api/v1/mom/attendance/qr/', body: {
      'token': token,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
    }));
  }

  // Mark attendance via employee code
  Future<Map<String, dynamic>> markAttendanceByCode(int momId, String employeeCode) async {
    return Map<String, dynamic>.from(await api.post('/api/v1/mom/$momId/attendance/code/', body: {
      'employee_code': employeeCode,
    }));
  }

  // Get attendance log
  Future<Map<String, dynamic>> getAttendanceLog(int momId) async {
    return Map<String, dynamic>.from(await api.get('/api/v1/mom/$momId/attendance/log/'));
  }

  // Get departments list
  Future<List<String>> getDepartments() async {
    final raw = await api.get('/api/v1/mom/departments/');
    return (raw as List).cast<String>();
  }

  // Get users by department
  Future<List<Map<String, dynamic>>> getUsersByDepartment(String departmentName) async {
    final raw = await api.get('/api/v1/mom/users-by-department/', query: {
      'department_name': departmentName,
    });
    return _rows(raw);
  }

  List<Map<String, dynamic>> _rows(dynamic data) {
    final value = data is List
        ? data
        : data is Map
            ? data['results']
            : null;
    return (value is List ? value : const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}

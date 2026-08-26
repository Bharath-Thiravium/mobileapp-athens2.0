import '../core/constants/api_constants.dart';
import '../core/network/api_client.dart';
import '../features/ptw/ptw_models.dart';

class PtwService {
  const PtwService(this.api);
  final ApiClient api;
  Future<List<PtwTemplate>> templates([String? projectId]) async =>
      _rows(await api.get(ApiConstants.ptwTemplates,
          query: _projectQuery(projectId)))
          .map(PtwTemplate.fromJson)
          .toList();
  Future<List<PtwPermitType>> permitTypes() async =>
      _rows(await api.get(ApiConstants.ptwPermitTypes))
          .map(PtwPermitType.fromJson)
          .toList();
  Future<({List<PtwPermit> results, int total})> permits({
    String? projectId,
    int page = 1,
    int pageSize = 20,
    String? search,
    String? status,
    String? dateFrom,
    String? dateTo,
  }) async {
    final raw = await api.get(ApiConstants.ptwPermits, query: {
      if (projectId != null && projectId.isNotEmpty) 'project_id': projectId,
      'page': '$page',
      'page_size': '$pageSize',
      if (search != null && search.isNotEmpty) 'search': search,
      if (status != null && status.isNotEmpty) 'status': status,
      if (dateFrom != null) 'date_from': dateFrom,
      if (dateTo != null) 'date_to': dateTo,
    });
    final rows = _rows(raw);
    final total = raw is Map ? (raw['count'] as num?)?.toInt() ?? rows.length : rows.length;
    return (results: rows.map(PtwPermit.fromJson).toList(), total: total);
  }

  Future<void> deletePermit(int permitId) =>
      api.post('${ApiConstants.ptwPermits}$permitId/delete/', body: {});
  Future<PtwPermit> create(Map<String, dynamic> payload) async =>
      PtwPermit.fromJson(Map<String, dynamic>.from(
          await api.post(ApiConstants.ptwPermits, body: payload)));

  /// Retrieves the full submitted permit, including its dynamic form data.
  Future<PtwPermit> permit(int permitId) async => PtwPermit.fromJson(
      Map<String, dynamic>.from(
          await api.get('${ApiConstants.ptwPermits}$permitId/')));

  /// Updates the editable permit fields from the PTW list.
  Future<PtwPermit> update(int permitId, Map<String, dynamic> payload) async =>
      PtwPermit.fromJson(Map<String, dynamic>.from(
          await api.put('${ApiConstants.ptwPermits}$permitId/', body: payload)));
  Future<List<Map<String, dynamic>>> eligibleVerifiers(
      String verifierType, String? projectId) async {
    final data = await api.get('/api/ptw/eligible-verifiers/', query: {
      'verifier_type': verifierType,
      if (projectId != null && projectId.isNotEmpty) 'project_id': projectId,
    });
    return _rows(data);
  }

  Future<Map<String, dynamic>> signaturePreview(int permitId) async =>
      Map<String, dynamic>.from(
          await api.get('/api/ptw/permits/$permitId/signature_preview/'));

  Future<void> addSignature(
          int permitId, Map<String, dynamic> payload) async =>
      api.post('/api/ptw/permits/$permitId/add_signature/', body: payload);

  /// Adds a signature supplied by the user as an image or PDF document.
  Future<void> addUploadedSignature(
          int permitId, {
          required List<int> bytes,
          required String filename,
          required Map<String, String> fields}) async =>
      api.multipart('/api/ptw/permits/$permitId/add_signature/',
          bytes: bytes,
          filename: filename,
          fieldName: 'signature_file',
          fields: fields);


  Map<String, String>? _projectQuery(String? projectId) =>
      projectId == null || projectId.isEmpty ? null : {'project_id': projectId};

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

import '../core/constants/api_constants.dart';
import '../core/models/domain_models.dart';
import '../core/network/api_client.dart';

class ModuleService {
  const ModuleService(this.api);
  final ApiClient api;
  Future<List<AppModule>> listEnabled(String projectId) async {
    dynamic data;
    try {
      data = await api
          .get(ApiConstants.projectModules, query: {'project_id': projectId});
    } on ApiException {
      data = await api.get(ApiConstants.enabledModules);
    }
    final values = data is List ? data : (data is Map ? data['results'] : null);
    var modules = (values is List ? values : const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((e) => e['is_enabled'] == true)
        .map(AppModule.fromJson)
        .where((e) => e.code.isNotEmpty)
        .toList();
    if (modules.isEmpty) {
      final enabled = await api.get(ApiConstants.enabledModules);
      final enabledValues = enabled is List
          ? enabled
          : (enabled is Map ? enabled['results'] : null);
      modules = (enabledValues is List ? enabledValues : const [])
          .whereType<Map>()
          .map((e) => AppModule.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.code.isNotEmpty)
          .toList();
    }
    return modules;
  }

  Future<Set<String>> permissions() async {
    final data = await api.get(ApiConstants.permissions);
    final values = data is Map ? data['permissions'] : null;
    return (values is List ? values : const []).map((e) => '$e').toSet();
  }

  Future<List<AppNotification>> notifications() async {
    final data =
        await api.get(ApiConstants.notifications, query: {'limit': '20'});
    final values = data is Map ? data['results'] : null;
    return (values is List ? values : const [])
        .whereType<Map>()
        .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<CompanyDetails> companyDetails() async {
    final data = await api.get(ApiConstants.companyDetails);
    return CompanyDetails.fromJson(Map<String, dynamic>.from(data as Map));
  }
}

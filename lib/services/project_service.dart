import '../core/constants/api_constants.dart';
import '../core/models/domain_models.dart';
import '../core/network/api_client.dart';

class ProjectService {
  const ProjectService(this.api);
  final ApiClient api;
  Future<List<Project>> list() async {
    final data = await api.get(ApiConstants.projects);
    final values = data is List ? data : (data is Map ? data['results'] : null);
    return (values is List ? values : const [])
        .whereType<Map>()
        .map((e) => Project.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

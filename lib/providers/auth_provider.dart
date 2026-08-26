import 'package:flutter/foundation.dart';
import '../core/models/domain_models.dart';
import '../core/network/api_client.dart';
import '../core/storage/session_storage.dart';
import '../services/auth_service.dart';
import '../services/module_service.dart';
import '../services/project_service.dart';

enum SessionStatus { loading, signedOut, signedIn }

class AuthProvider extends ChangeNotifier {
  AuthProvider() {
    const storage = SessionStorage();
    api = ApiClient(storage);
    auth = AuthService(api, storage);
    projectsService = ProjectService(api);
    moduleService = ModuleService(api);
  }
  late final ApiClient api;
  late final AuthService auth;
  late final ProjectService projectsService;
  late final ModuleService moduleService;
  SessionStatus status = SessionStatus.loading;
  AppUser? user;
  Project? project;
  List<Project> projects = const [];
  List<AppModule> modules = const [];
  List<AppNotification> notifications = const [];
  Set<String> permissions = const {};
  CompanyDetails? company;
  String? error;
  bool busy = false;

  Future<void> initialize() async {
    user = await auth.restore();
    status = user == null ? SessionStatus.signedOut : SessionStatus.signedIn;
    if (user != null) await _loadProjects();
    notifyListeners();
  }

  Future<bool> login(String credential, String password) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      user = await auth.login(credential, password);
      status = SessionStatus.signedIn;
      await _loadProjects();
      return true;
    } on ApiException catch (e) {
      error = e.message;
      return false;
    } catch (_) {
      error = 'Something went wrong. Please try again later.';
      return false;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _loadProjects() async {
    try {
      projects = await projectsService.list();
      final assigned = user?.projectId;
      if (projects.isEmpty && assigned != null) {
        projects = [
          Project(
            id: assigned,
            tenantId: user?.companyId ?? '',
            name: user?.companyName ?? 'Assigned Project',
          ),
        ];
      }
      final saved = await const SessionStorage().projectId;
      if (projects.length == 1) project = projects.first;
      final preferred = saved ?? assigned;
      if (preferred != null) {
        for (final item in projects) {
          if (item.id == preferred) project = item;
        }
      }
      if (project != null) await selectProject(project!);
    } on ApiException catch (e) {
      error = e.message;
    }
  }

  Future<void> selectProject(Project value) async {
    busy = true;
    project = value;
    error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        moduleService.listEnabled(value.id),
        moduleService.permissions(),
        moduleService.notifications(),
      ]);
      modules = user?.modulesUnlocked == false
          ? const []
          : results[0] as List<AppModule>;
      permissions = results[1] as Set<String>;
      notifications = results[2] as List<AppNotification>;
      try {
        company = await moduleService.companyDetails();
      } on ApiException {
        company = CompanyDetails(name: user?.companyName ?? 'Company');
      }
      await const SessionStorage().saveProjectId(value.id);
    } on ApiException catch (e) {
      error = e.message;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    if (project != null) await selectProject(project!);
  }

  Future<void> reloadUser() async {
    final refreshed = await auth.restore();
    if (refreshed != null) {
      user = refreshed;
      notifyListeners();
    }
  }

  Future<void> logout() async {
    busy = true;
    notifyListeners();
    await auth.logout();
    user = null;
    project = null;
    projects = const [];
    modules = const [];
    company = null;
    status = SessionStatus.signedOut;
    busy = false;
    notifyListeners();
  }
}

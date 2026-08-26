import '../core/constants/api_constants.dart';
import '../core/models/domain_models.dart';
import '../core/network/api_client.dart';
import '../core/storage/session_storage.dart';

class AuthService {
  AuthService(this.api, this.storage);
  final ApiClient api;
  final SessionStorage storage;

  Future<AppUser> login(String credential, String password) async {
    final loginId = credential.trim();
    final data = Map<String, dynamic>.from(await api.post(ApiConstants.login,
        authenticated: false,
        body: {
          'credential': loginId,
          'email': loginId,
          'username': loginId,
          'password': password,
        }));
    if (data['requires_2fa'] == true) {
      throw const ApiException(
          'Two-factor authentication is required. Complete sign-in on the web portal.');
    }
    final access = data['access']?.toString();
    final refresh = data['refresh']?.toString();
    if (access == null || refresh == null) {
      throw const ApiException(
          'The server returned an incomplete login response.');
    }
    final userJson = data['user'] is Map
        ? Map<String, dynamic>.from(data['user'] as Map)
        : <String, dynamic>{};
    userJson.putIfAbsent('id', () => data['user_id'] ?? data['id']);
    userJson.putIfAbsent(
        'email', () => data['email'] ?? data['username'] ?? loginId);
    userJson.putIfAbsent(
        'username', () => data['username'] ?? data['email'] ?? loginId);
    userJson.putIfAbsent(
        'user_type', () => data['django_user_type'] ?? data['usertype']);
    userJson.putIfAbsent(
        'role_type', () => data['role_type'] ?? data['admin_type']);
    for (final field in const [
      'athens_tenant_id',
      'company_id',
      'project_id',
      'company_name',
      'designation',
      'job_title',
      'role_label',
      'employee_id',
      'employee_code',
      'department',
      'department_name',
      'modules_unlocked',
      'module_access_enabled',
      'profile_completed',
      'approval_status',
      'workflow_approval_status',
      'training_status',
      'access_level',
      'status',
    ]) {
      userJson.putIfAbsent(field, () => data[field]);
    }
    late final AppUser user;
    try {
      user = AppUser.fromJson(userJson);
    } on FormatException catch (error) {
      throw ApiException(error.message);
    }
    await storage.saveTokens(access, refresh);
    await storage.saveUser(user);
    return user;
  }

  Future<AppUser?> restore() async {
    if (await storage.refreshToken == null) return null;
    try {
      final data = Map<String, dynamic>.from(await api.get(ApiConstants.me));
      final user = AppUser.fromJson(data);
      await storage.saveUser(user);
      return user;
    } catch (_) {
      await storage.clear();
      return null;
    }
  }

  Future<void> logout() async {
    final refresh = await storage.refreshToken;
    try {
      if (refresh != null) {
        await api.post(ApiConstants.logout, body: {'refresh': refresh});
      }
    } finally {
      await storage.clear();
    }
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await api.post(ApiConstants.changePassword, body: {
      'current_password': currentPassword,
      'new_password': newPassword,
      'confirm_password': confirmPassword,
    });
  }
}

abstract final class ApiConstants {
  static const baseUrl = String.fromEnvironment('ATHENS_API_BASE_URL',
      defaultValue: 'https://www.ai-athens.cloud');
  static const login = '/api/auth/login/';
  static const refresh = '/api/auth/token/refresh/';
  static const logout = '/api/auth/logout/';
  static const changePassword =
      '/api/auth/company-dashboard/security/password-change/';
  static const me = '/api/auth/me/';
  static const permissions = '/api/auth/me/permissions/';
  static const projects = '/api/projects/projects/';
  static const projectModules = '/api/control-plane/project-modules/';
  static const enabledModules = '/api/control-plane/project-modules/enabled/';
  static const notifications = '/api/auth/notifications/';
  static const companyDetails = '/api/auth/company/details/';
  static const ptwTemplates = '/api/ptw/master-templates/tenant-active/';
  static const ptwPermits = '/api/ptw/permits/';
  static const ptwPermitTypes = '/api/ptw/permit-types/';
  static const inductionAssigned = '/api/training/induction/assigned/';
  static const inductionAttend = '/api/training/induction/attend/';
  static const inductionPrograms = '/api/training/induction/programs/';
  static const userProfileSubmit = '/api/user/profile/submit';
}

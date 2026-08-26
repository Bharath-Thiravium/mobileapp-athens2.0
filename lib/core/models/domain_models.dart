enum UserRole { projectAdmin, projectUser }

enum CompanyLayer { client, epc, contractor }

enum WorkflowStage { creation, verification, approval }

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.companyId,
    this.projectId,
    this.companyName,
    this.adminType,
    this.companyType,
    this.designation,
    this.employeeId,
    this.department,
    this.modulesUnlocked = true,
    this.profileCompleted = false,
    this.approvalStatus,
    this.workflowApprovalStatus,
    this.trainingStatus,
    this.accessLevel,
    this.userStatus,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? companyId;
  final String? projectId;
  final String? companyName;
  final String? adminType;
  final String? companyType;
  final String? designation;
  final String? employeeId;
  final String? department;
  final bool modulesUnlocked;
  final bool profileCompleted;
  final String? approvalStatus;
  final String? workflowApprovalStatus;
  final String? trainingStatus;
  final String? accessLevel;
  final String? userStatus;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final userType = '${json['user_type'] ?? ''}'.toLowerCase();
    final roleType = '${json['role_type'] ?? ''}'.toLowerCase();
    if (userType != 'companyuser' || !{'admin', 'user'}.contains(roleType)) {
      throw const FormatException('This account does not have mobile access.');
    }
    return AppUser(
      id: '${json['id']}',
      name: '${json['name'] ?? json['username'] ?? json['email'] ?? 'User'}',
      email: '${json['email'] ?? ''}',
      role: roleType == 'admin' ? UserRole.projectAdmin : UserRole.projectUser,
      companyId:
          _nullableString(json['athens_tenant_id'] ?? json['company_id']),
      projectId: _nullableString(json['project_id']),
      companyName: _nullableString(json['company_name']),
      adminType: _nullableString(json['admin_type']),
      companyType: _nullableString(json['company_type']),
      designation: _nullableString(json['designation'] ?? json['job_title'] ?? json['role_label']),
      employeeId: _nullableString(json['employee_id'] ?? json['employee_code']),
      department: _nullableString(json['department'] ?? json['department_name']),
      // Enabled modules are loaded from the project module API. An omitted
      // legacy flag must not hide every module for existing project users.
      modulesUnlocked: json['modules_unlocked'] != false &&
          json['module_access_enabled'] != false,
      profileCompleted: json['profile_completed'] == true,
      approvalStatus: _nullableString(json['approval_status']),
      workflowApprovalStatus: _nullableString(json['workflow_approval_status']),
      trainingStatus: _nullableString(json['training_status']),
      accessLevel: _nullableString(json['access_level']),
      userStatus: _nullableString(json['status']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'user_type': 'companyuser',
        'role_type': role == UserRole.projectAdmin ? 'admin' : 'user',
        'company_id': companyId,
        'project_id': projectId,
        'company_name': companyName,
        'admin_type': adminType,
        'company_type': companyType,
        'designation': designation,
        'employee_id': employeeId,
        'department': department,
        'modules_unlocked': modulesUnlocked,
        'profile_completed': profileCompleted,
        'approval_status': approvalStatus,
        'workflow_approval_status': workflowApprovalStatus,
        'training_status': trainingStatus,
        'access_level': accessLevel,
        'status': userStatus,
      };
}

String? _nullableString(Object? value) =>
    value == null || '$value'.isEmpty || '$value' == 'null' ? null : '$value';

class Company {
  const Company({
    required this.id,
    required this.name,
    required this.layer,
    required this.subscriptionActive,
    required this.enabledModules,
  });

  final String id;
  final String name;
  final CompanyLayer layer;
  final bool subscriptionActive;
  final Set<String> enabledModules;
}

class Project {
  const Project({
    required this.id,
    required this.tenantId,
    required this.name,
    this.location = '',
    this.progress = 0,
    this.companyCount = 0,
    this.code = '',
    this.status = 'active',
    this.latitude,
    this.longitude,
  });

  final String id;
  final String tenantId;
  final String name;
  final String location;
  final double progress;
  final int companyCount;
  final String code;
  final String status;
  final double? latitude;
  final double? longitude;

  factory Project.fromJson(Map<String, dynamic> json) => Project(
        id: '${json['id']}',
        tenantId: '${json['company'] ?? ''}',
        name: '${json['name'] ?? json['projectName'] ?? 'Project'}',
        location: '${json['location'] ?? ''}',
        latitude: double.tryParse('${json['latitude'] ?? ''}'),
        longitude: double.tryParse('${json['longitude'] ?? ''}'),
        code: '${json['code'] ?? ''}',
        status: '${json['status'] ?? 'active'}',
        companyCount: (json['members_count'] as num?)?.toInt() ?? 0,
      );
}

class AppModule {
  const AppModule({required this.code, required this.name});
  final String code;
  final String name;

  static const names = <String, String>{
    'ergon_tasks': 'Task Management',
    'ergon_planner': 'Daily Planner',
    'ergon_followups': 'Follow-ups',
    'ergon_advance': 'Advance & Expenses',
    'ergon_manpower': 'Manpower & Machinery',
    'ergon_ledger': 'Financial Ledger',
    'workforce_profile': 'Workforce Profiles',
    'workforce_attendance': 'Attendance',
    'workforce_leave': 'Leave Management',
    'ptw': 'Permit to Work',
    'incident': 'Incident Management',
    'safety': 'Safety Observation',
    'training': 'Training',
  };

  factory AppModule.fromJson(Map<String, dynamic> json) {
    final code = '${json['module_code'] ?? ''}';
    return AppModule(code: code, name: names[code] ?? _title(code));
  }

  static String _title(String value) => value
      .split('_')
      .map((word) =>
          word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}

class AppNotification {
  const AppNotification(
      {required this.id,
      required this.title,
      required this.message,
      required this.read});
  final String id;
  final String title;
  final String message;
  final bool read;
  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: '${json['id']}',
        title: '${json['title'] ?? 'Notification'}',
        message: '${json['message'] ?? ''}',
        read: json['read'] == true,
      );
}

class CompanyDetails {
  const CompanyDetails({
    required this.name,
    this.logoUrl,
    this.address = '',
    this.email = '',
    this.phone = '',
  });
  final String name;
  final String? logoUrl;
  final String address;
  final String email;
  final String phone;

  factory CompanyDetails.fromJson(Map<String, dynamic> json) => CompanyDetails(
        name: '${json['company_name'] ?? 'Company'}',
        logoUrl: _nullableString(json['company_logo'] ??
            json['company_logo_url'] ??
            json['logo_url'] ??
            json['logo']),
        address: '${json['registered_address'] ?? ''}',
        email: '${json['contact_email'] ?? ''}',
        phone: '${json['contact_phone'] ?? ''}',
      );
}

class WorkflowAssignment {
  const WorkflowAssignment({
    required this.stage,
    required this.companyName,
    required this.layer,
  });

  final WorkflowStage stage;
  final String companyName;
  final CompanyLayer layer;
}

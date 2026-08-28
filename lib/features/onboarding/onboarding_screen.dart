import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  final _files = <String, PlatformFile>{};
  bool _saving = false;

  static const _requiredFields = <String, String>{
    'name': 'Full Name', 'dob': 'Date of Birth', 'gender': 'Gender',
    'blood_group': 'Blood Group', 'nationality': 'Nationality',
    'marital_status': 'Marital Status', 'phone': 'Mobile Number',
    'personal_email': 'Personal Email', 'address': 'Address',
    'emergency_contact_name': 'Emergency Contact Name',
    'emergency_contact': 'Emergency Contact Number', 'employee_id': 'Employee ID',
    'department': 'Department', 'designation': 'Designation',
    'reporting_manager': 'Reporting Manager', 'joining_date': 'Joining Date',
    'work_location': 'Work Location', 'aadhaar_number': 'Aadhaar Number',
    'pan_number': 'PAN Number', 'years_experience': 'Years of Experience',
    'ppe_experience': 'PPE Knowledge', 'equipment_experience': 'Equipment Knowledge',
    'high_risk_experience': 'High-risk Work Experience',
    'fitness_declaration': 'Fitness Declaration',
  };

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    for (final entry in _requiredFields.entries) {
      _fields[entry.key] = TextEditingController(text: switch (entry.key) {
        'name' => user?.name ?? '',
        'personal_email' => user?.email ?? '',
        'employee_id' => user?.employeeId ?? '',
        'department' => user?.department ?? '',
        'designation' => user?.designation ?? '',
        'nationality' => 'Indian',
        _ => '',
      });
    }
    for (final key in const ['alternate_phone', 'safety_certifications', 'allergies', 'medical_conditions']) {
      _fields[key] = TextEditingController();
    }
  }

  @override
  void dispose() {
    for (final c in _fields.values) { c.dispose(); }
    super.dispose();
  }

  Future<void> _chooseFile(String key) async {
    final result = await FilePicker.platform.pickFiles(
      withData: true, type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (result?.files.singleOrNull case final file?) {
      setState(() => _files[key] = file);
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    for (final key in const ['profile_photo', 'id_document', 'pan_document']) {
      if (!_files.containsKey(key)) {
        _snack('Please attach ${key.replaceAll('_', ' ')}.');
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final fields = <String, String>{
        for (final e in _fields.entries) e.key: e.value.text.trim(),
        'profile_completed': 'true',
        'approval_status': 'waiting_admin_approval',
        'training_status': 'not_started',
        'access_level': 'restricted',
        'draft': 'false',
      };
      final files = <http.MultipartFile>[];
      for (final e in _files.entries) {
        final bytes = e.value.bytes;
        if (bytes == null) throw ApiException('Unable to read ${e.value.name}.');
        files.add(http.MultipartFile.fromBytes(e.key, bytes, filename: e.value.name));
      }
      await context.read<AuthProvider>().api.multipartFiles(
        '/api/user/profile/submit',
        fields: fields, files: files,
      );
      if (!mounted) return;
      await context.read<AuthProvider>().reloadUser();
      _snack('Profile submitted. Waiting for admin approval.');
    } on ApiException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user!;
    final company = auth.company;

    final waiting = user.profileCompleted &&
        (user.approvalStatus == 'waiting_admin_approval' ||
            user.workflowApprovalStatus == 'waiting_admin_approval' ||
            user.userStatus == 'pending_approval');

    if (waiting) {
      return _WaitingApprovalScreen(
        user: user,
        company: company,
        onLogout: () => context.read<AuthProvider>().logout(),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(children: [
          if (company?.logoUrl != null)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(company!.logoUrl!, height: 30, width: 30,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.business, size: 24)),
              ),
            ),
          Text(company?.name ?? 'Athens Enterprise',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
        ]),
        actions: [
          IconButton(
            onPressed: () => context.read<AuthProvider>().logout(),
            icon: const Icon(Icons.logout_outlined, color: Color(0xFF64748B)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(18), children: [
          // Header info card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFBFDBFE)),
            ),
            child: Row(children: [
              const Icon(Icons.info_outline, color: Color(0xFF2563EB), size: 20),
              const SizedBox(width: 10),
              const Expanded(child: Text(
                'Complete your profile details to get admin approval and access the induction training.',
                style: TextStyle(fontSize: 12, color: Color(0xFF1D4ED8), height: 1.4),
              )),
            ]),
          ),
          const SizedBox(height: 18),
          _section('Personal Details', ['name', 'dob', 'gender', 'blood_group', 'nationality', 'marital_status']),
          _section('Contact Details', ['phone', 'alternate_phone', 'personal_email', 'address', 'emergency_contact_name', 'emergency_contact']),
          _section('Employment Details', ['employee_id', 'department', 'designation', 'reporting_manager', 'joining_date', 'work_location']),
          _section('Government Verification', ['aadhaar_number', 'pan_number']),
          _section('Safety & Medical', ['years_experience', 'safety_certifications', 'ppe_experience', 'equipment_experience', 'high_risk_experience', 'allergies', 'medical_conditions', 'fitness_declaration']),
          _upload('profile_photo', 'Employee Photo'),
          _upload('id_document', 'Aadhaar Document'),
          _upload('pan_document', 'PAN Document'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _saving ? null : _submit,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB),
              minimumSize: const Size.fromHeight(48),
            ),
            icon: _saving
                ? const SizedBox.square(dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_outlined),
            label: Text(_saving ? 'Submitting...' : 'Submit for Approval'),
          ),
          const SizedBox(height: 20),
        ]),
      ),
    );
  }

  Widget _section(String title, List<String> keys) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: Color(0xFFE2E8F0)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Color(0xFF111827))),
        const SizedBox(height: 12),
        ...keys.map((key) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextFormField(
            controller: _fields[key],
            maxLines: key == 'address' || key.contains('experience') ||
                key.contains('conditions') || key == 'fitness_declaration' ? 2 : 1,
            keyboardType: key.contains('phone') || key == 'aadhaar_number'
                ? TextInputType.phone
                : key == 'personal_email' ? TextInputType.emailAddress : null,
            decoration: InputDecoration(labelText: _requiredFields[key] ?? _label(key)),
            validator: _requiredFields.containsKey(key)
                ? (v) => v == null || v.trim().isEmpty ? '${_requiredFields[key]} is required' : null
                : null,
          ),
        )),
      ]),
    ),
  );

  Widget _upload(String key, String label) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: Color(0xFFE2E8F0)),
    ),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        const Icon(Icons.upload_file_outlined, color: Color(0xFF64748B)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          Text(_files[key]?.name ?? 'PDF, JPG or PNG required',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
        ])),
        const SizedBox(width: 12),
        OutlinedButton(onPressed: () => _chooseFile(key), child: const Text('Choose')),
      ]),
    ),
  );

  String _label(String key) =>
      key.split('_').map((w) => '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
}

// ── Waiting for Admin Approval screen ─────────────────────────────────────
class _WaitingApprovalScreen extends StatelessWidget {
  const _WaitingApprovalScreen({
    required this.user,
    required this.company,
    required this.onLogout,
  });
  final dynamic user;
  final dynamic company;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Row(children: [
          if (company?.logoUrl != null)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(company!.logoUrl!, height: 30, width: 30,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.business, size: 24)),
              ),
            ),
          Text(company?.name ?? 'Athens Enterprise',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
        ]),
        actions: [
          IconButton(onPressed: onLogout,
              icon: const Icon(Icons.logout_outlined, color: Color(0xFF64748B))),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        // Company + employee card
        _CompanyEmployeeCard(user: user, company: company),
        const SizedBox(height: 16),
        // Waiting status card
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFDE68A)),
            boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 2))],
          ),
          child: Column(children: [
            Container(
              width: 64, height: 64,
              decoration: const BoxDecoration(color: Color(0xFFFFFBEB), shape: BoxShape.circle),
              child: const Icon(Icons.hourglass_top_rounded, size: 34, color: Color(0xFFF59E0B)),
            ),
            const SizedBox(height: 16),
            const Text('Waiting for Admin Approval',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            const SizedBox(height: 8),
            const Text(
              'Your profile has been submitted successfully. An admin will review and approve your account. You will be notified once approved.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.5),
            ),
            const SizedBox(height: 20),
            // Progress steps
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(children: [
                _step(Icons.assignment_turned_in_outlined, 'Profile Submitted', true),
                _vline(true),
                _step(Icons.verified_user_outlined, 'Admin Approval', false, active: true),
                _vline(false),
                _step(Icons.school_outlined, 'Induction Training', false),
                _vline(false),
                _step(Icons.dashboard_outlined, 'Dashboard Access', false),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _step(IconData icon, String label, bool done, {bool active = false}) =>
      Row(children: [
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(
            color: done ? const Color(0xFF2563EB) : active ? const Color(0xFFFFFBEB) : const Color(0xFFF1F5F9),
            shape: BoxShape.circle,
            border: Border.all(
              color: done ? const Color(0xFF2563EB) : active ? const Color(0xFFF59E0B) : const Color(0xFFCBD5E1),
              width: 2,
            ),
          ),
          child: Icon(icon, size: 15,
              color: done ? Colors.white : active ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: TextStyle(
          fontSize: 13, fontWeight: FontWeight.w600,
          color: done ? const Color(0xFF111827) : active ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
        ))),
        if (active)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: const Text('In Progress', style: TextStyle(fontSize: 10, color: Color(0xFFF59E0B), fontWeight: FontWeight.w600)),
          ),
      ]);

  Widget _vline(bool done) => Padding(
    padding: const EdgeInsets.only(left: 15),
    child: Container(width: 2, height: 22,
        color: done ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0)),
  );
}

class _CompanyEmployeeCard extends StatelessWidget {
  const _CompanyEmployeeCard({required this.user, required this.company});
  final dynamic user;
  final dynamic company;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Company row
        Row(children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: company?.logoUrl != null
                ? ClipRRect(borderRadius: BorderRadius.circular(10),
                    child: Image.network(company!.logoUrl!, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(Icons.business, color: Color(0xFF2563EB), size: 28)))
                : const Icon(Icons.business, color: Color(0xFF2563EB), size: 28),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(company?.name ?? user.companyName ?? 'Company',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            if (company?.address != null && (company!.address as String).isNotEmpty)
              Text(company!.address as String,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ])),
        ]),
        const SizedBox(height: 16),
        const Divider(height: 1, color: Color(0xFFF1F5F9)),
        const SizedBox(height: 14),
        // Employee details grid
        Wrap(spacing: 20, runSpacing: 12, children: [
          _detail(Icons.person_outline, 'Name', '${user.name}'),
          _detail(Icons.email_outlined, 'Email', '${user.email}'),
          if (user.designation != null)
            _detail(Icons.work_outline, 'Designation', '${user.designation}'),
          if (user.department != null)
            _detail(Icons.domain_outlined, 'Department', '${user.department}'),
          if (user.employeeId != null)
            _detail(Icons.badge_outlined, 'Employee ID', '${user.employeeId}'),
          if (company?.phone != null && (company!.phone as String).isNotEmpty)
            _detail(Icons.phone_outlined, 'Company Phone', '${company!.phone}'),
        ]),
      ]),
    );
  }

  Widget _detail(IconData icon, String label, String value) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 14, color: const Color(0xFF64748B)),
      const SizedBox(width: 5),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF94A3B8))),
        Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
      ]),
    ],
  );
}

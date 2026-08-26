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
    for (final controller in _fields.values) { controller.dispose(); }
    super.dispose();
  }

  Future<void> _chooseFile(String key) async {
    final result = await FilePicker.platform.pickFiles(withData: true, type: FileType.custom, allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png']);
    if (result?.files.singleOrNull case final file?) setState(() => _files[key] = file);
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    for (final key in const ['profile_photo', 'id_document', 'pan_document']) {
      if (!_files.containsKey(key)) {
        _message('Please attach ${key.replaceAll('_', ' ')}.');
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final fields = <String, String>{
        for (final entry in _fields.entries) entry.key: entry.value.text.trim(),
        'profile_completed': 'true', 'approval_status': 'waiting_admin_approval',
        'training_status': 'not_started', 'access_level': 'restricted', 'draft': 'false',
      };
      final files = <http.MultipartFile>[];
      for (final entry in _files.entries) {
        final bytes = entry.value.bytes;
        if (bytes == null) throw ApiException('Unable to read ${entry.value.name}. Please choose the file again.');
        files.add(http.MultipartFile.fromBytes(entry.key, bytes, filename: entry.value.name));
      }
      await context.read<AuthProvider>().api.multipartFiles('/api/user/profile/submit', fields: fields, files: files);
      if (!mounted) return;
      await context.read<AuthProvider>().reloadUser();
      _message('Profile submitted. It is now waiting for admin approval.');
    } on ApiException catch (error) {
      _message(error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user!;
    final waiting = user.profileCompleted &&
        (user.approvalStatus == 'waiting_admin_approval' || user.userStatus == 'pending_approval');
    if (waiting) return _WaitingApproval(onLogout: () => context.read<AuthProvider>().logout());
    return Scaffold(
      appBar: AppBar(title: const Text('Complete Profile Verification'), actions: [IconButton(onPressed: () => context.read<AuthProvider>().logout(), icon: const Icon(Icons.logout_outlined))]),
      body: Form(
        key: _formKey,
        child: ListView(padding: const EdgeInsets.all(18), children: [
          const Text('Complete your details for admin approval and induction training access.', style: TextStyle(color: Color(0xFF64748B))),
          const SizedBox(height: 18),
          _section('Personal Details', ['name', 'dob', 'gender', 'blood_group', 'nationality', 'marital_status']),
          _section('Contact Details', ['phone', 'alternate_phone', 'personal_email', 'address', 'emergency_contact_name', 'emergency_contact']),
          _section('Employment Details', ['employee_id', 'department', 'designation', 'reporting_manager', 'joining_date', 'work_location']),
          _section('Government Verification', ['aadhaar_number', 'pan_number']),
          _section('Safety and Medical', ['years_experience', 'safety_certifications', 'ppe_experience', 'equipment_experience', 'high_risk_experience', 'allergies', 'medical_conditions', 'fitness_declaration']),
          _upload('profile_photo', 'Employee Photo'), _upload('id_document', 'Aadhaar Document'), _upload('pan_document', 'PAN Document'),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: _saving ? null : _submit, icon: _saving ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_outlined), label: Text(_saving ? 'Submitting...' : 'Submit for Approval')),
        ]),
      ),
    );
  }

  Widget _section(String title, List<String> keys) => Card(
        margin: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 12),
              ...keys.map(
                (key) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextFormField(
                    controller: _fields[key],
                    maxLines: key == 'address' ||
                            key.contains('experience') ||
                            key.contains('conditions') ||
                            key == 'fitness_declaration'
                        ? 2
                        : 1,
                    keyboardType: key.contains('phone') || key == 'aadhaar_number'
                        ? TextInputType.phone
                        : key == 'personal_email'
                            ? TextInputType.emailAddress
                            : null,
                    decoration: InputDecoration(
                        labelText: _requiredFields[key] ?? _label(key)),
                    validator: _requiredFields.containsKey(key)
                        ? (value) => value == null || value.trim().isEmpty
                            ? '${_requiredFields[key]} is required'
                            : null
                        : null,
                  ),
                ),
              ),
            ],
          ),
        ),
  );

  Widget _upload(String key, String label) => Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 390;
            final details = Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    _files[key]?.name ?? 'PDF, JPG or PNG required',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            );
            final button = OutlinedButton(
              onPressed: () => _chooseFile(key),
              child: const Text('Choose file'),
            );
            return Padding(
              padding: const EdgeInsets.all(12),
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.upload_file_outlined),
                            const SizedBox(width: 12),
                            details,
                          ],
                        ),
                        const SizedBox(height: 8),
                        Align(alignment: Alignment.centerRight, child: button),
                      ],
                    )
                  : Row(
                      children: [
                        const Icon(Icons.upload_file_outlined),
                        const SizedBox(width: 12),
                        details,
                        const SizedBox(width: 12),
                        button,
                      ],
                    ),
            );
          },
        ),
      );

  String _label(String key) => key.split('_').map((word) => '${word[0].toUpperCase()}${word.substring(1)}').join(' ');
}

class _WaitingApproval extends StatelessWidget {
  const _WaitingApproval({required this.onLogout});
  final VoidCallback onLogout;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Onboarding Status'), actions: [IconButton(onPressed: onLogout, icon: const Icon(Icons.logout_outlined))]),
    body: const Center(child: Padding(padding: EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.hourglass_top_rounded, size: 58, color: Color(0xFFF59E0B)), SizedBox(height: 16),
      Text('Waiting for Admin Approval', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)), SizedBox(height: 8),
      Text('Your profile was submitted successfully. Induction training access will appear here after an admin approves it.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF64748B))),
    ]))),
  );
}

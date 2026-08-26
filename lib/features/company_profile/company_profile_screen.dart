import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';

class CompanyProfileScreen extends StatefulWidget {
  const CompanyProfileScreen({super.key});

  @override
  State<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends State<CompanyProfileScreen> {
  final formKey = GlobalKey<FormState>();
  final company = TextEditingController();
  final address = TextEditingController();
  final phone = TextEditingController();
  final designation = TextEditingController();
  final aadhaar = TextEditingController();
  final pan = TextEditingController();
  bool loading = true;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await context
          .read<AuthProvider>()
          .api
          .get('/api/auth/company/details/');
      if (data is Map) {
        company.text = '${data['company_name'] ?? ''}';
        address.text = '${data['registered_address'] ?? ''}';
        phone.text = '${data['contact_phone'] ?? ''}';
        designation.text = '${data['designation'] ?? ''}';
        aadhaar.text = '${data['aadhaar_number'] ?? data['aadhaar'] ?? ''}';
        pan.text = '${data['pan_number'] ?? ''}';
      }
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;

  String? _aadhaar(String? value) {
    final clean = (value ?? '').replaceAll(' ', '');
    if (clean.isEmpty) return 'This field is required';
    return RegExp(r'^\d{12}$').hasMatch(clean)
        ? null
        : 'Aadhaar number must contain 12 digits';
  }

  String? _pan(String? value) {
    final clean = (value ?? '').trim().toUpperCase();
    if (clean.isEmpty) return 'This field is required';
    return RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(clean)
        ? null
        : 'Enter a valid PAN number (e.g. ABCDE1234F)';
  }

  Future<void> _save() async {
    if (!(formKey.currentState?.validate() ?? false) || saving) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await context.read<AuthProvider>().api.put(
        '/api/auth/company/details/',
        body: {
          'company_name': company.text.trim(),
          'registered_address': address.text.trim(),
          'contact_phone': phone.text.trim(),
          'designation': designation.text.trim(),
          'aadhaar_number': aadhaar.text.replaceAll(' ', ''),
          'pan_number': pan.text.trim().toUpperCase(),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Company profile submitted successfully.')));
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  void dispose() {
    for (final controller in
        [company, address, phone, designation, aadhaar, pan]) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _field(String label, TextEditingController controller,
      {int lines = 1,
      TextInputType? keyboard,
      String? Function(String?)? validator,
      TextCapitalization capitalization = TextCapitalization.none}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: TextFormField(
        controller: controller,
        maxLines: lines,
        keyboardType: keyboard,
        textCapitalization: capitalization,
        validator: validator ?? _required,
        decoration: InputDecoration(
          labelText: '$label *',
          alignLabelWithHint: lines > 1,
          border: const OutlineInputBorder(),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Center(
        child: Container(
          width: 620,
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFFE2E8F0)),
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(color: Color(0x140F172A), blurRadius: 18, offset: Offset(0, 8))
            ],
          ),
          child: Form(
            key: formKey,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Row(children: [
                CircleAvatar(
                    backgroundColor: Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    child: Icon(Icons.apartment, size: 20)),
              ]),
              const SizedBox(height: 18),
              const Text('Edit your company profile',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 5),
              const Text(
                'Changes will be sent to the Master Admin for approval. Your logo remains managed by the Super Admin.',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
              ),
              const SizedBox(height: 20),
              if (error != null) Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFFEF2F2), borderRadius: BorderRadius.circular(8)),
                child: Text(error!, style: const TextStyle(color: Color(0xFFB91C1C))),
              ),
              _field('Company name', company, capitalization: TextCapitalization.words),
              _field('Registered address', address, lines: 3, capitalization: TextCapitalization.sentences),
              _field('Contact phone', phone, keyboard: TextInputType.phone),
              _field('Designation', designation, capitalization: TextCapitalization.words),
              _field('Aadhaar number', aadhaar, keyboard: TextInputType.number, validator: _aadhaar),
              _field('PAN number', pan, capitalization: TextCapitalization.characters, validator: _pan),
              const SizedBox(height: 3),
              FilledButton(
                onPressed: saving ? null : _save,
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    padding: const EdgeInsets.symmetric(vertical: 15)),
                child: saving
                    ? const SizedBox(width: 19, height: 19, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Save and submit changes'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

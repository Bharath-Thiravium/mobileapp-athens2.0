import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_client.dart';
import '../../providers/auth_provider.dart';

class InductionGateScreen extends StatefulWidget {
  const InductionGateScreen({super.key});
  @override
  State<InductionGateScreen> createState() => _InductionGateScreenState();
}

class _InductionGateScreenState extends State<InductionGateScreen> {
  Map<String, dynamic>? _induction;
  bool _loading = true;
  String? _error;
  bool _attending = false;
  final _tokenCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _tokenCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final api = context.read<AuthProvider>().api;
      final data = await api.get(ApiConstants.inductionAssigned);
      if (mounted) {
        setState(() {
          _induction = data is Map ? Map<String, dynamic>.from(data) : null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _attend() async {
    final token = _tokenCtrl.text.trim();
    if (token.isEmpty) {
      _snack('Enter the session token to mark attendance.');
      return;
    }
    setState(() => _attending = true);
    try {
      final api = context.read<AuthProvider>().api;
      await api.post(ApiConstants.inductionAttend, body: {'token': token});
      await context.read<AuthProvider>().reloadUser();
      if (mounted) _snack('Induction completed! Welcome aboard.');
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _attending = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user!;
    final company = auth.company;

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
            onPressed: () => auth.logout(),
            icon: const Icon(Icons.logout_outlined, color: Color(0xFF64748B)),
            tooltip: 'Logout',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(padding: const EdgeInsets.all(20), children: [
                _CompanyEmployeeCard(user: user, company: company),
                const SizedBox(height: 16),
                _OnboardingTimeline(user: user),
                const SizedBox(height: 16),
                _InductionCard(
                  induction: _induction,
                  error: _error,
                  tokenCtrl: _tokenCtrl,
                  attending: _attending,
                  onAttend: _attend,
                  onRefresh: _load,
                ),
                const SizedBox(height: 20),
              ]),
            ),
    );
  }
}

// ── Company + Employee details card ───────────────────────────────────────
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
            Text(company?.name ?? '${user.companyName ?? 'Company'}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            if (company?.address != null && (company!.address as String).isNotEmpty)
              Text(company!.address as String,
                  style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          ])),
          // Approval status badge
          _ApprovalBadge(status: '${user.approvalStatus ?? user.workflowApprovalStatus ?? 'pending'}'),
        ]),
        const SizedBox(height: 16),
        const Divider(height: 1, color: Color(0xFFF1F5F9)),
        const SizedBox(height: 14),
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

class _ApprovalBadge extends StatelessWidget {
  const _ApprovalBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final approved = status == 'approved';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: approved ? const Color(0xFFDCFCE7) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: approved ? const Color(0xFF86EFAC) : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(
          approved ? Icons.verified_outlined : Icons.hourglass_top_rounded,
          size: 13,
          color: approved ? const Color(0xFF16A34A) : const Color(0xFFF59E0B),
        ),
        const SizedBox(width: 5),
        Text(
          approved ? 'Approved' : 'Pending Approval',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: approved ? const Color(0xFF16A34A) : const Color(0xFFF59E0B),
          ),
        ),
      ]),
    );
  }
}

// ── Onboarding status timeline ─────────────────────────────────────────────
class _OnboardingTimeline extends StatelessWidget {
  const _OnboardingTimeline({required this.user});
  final dynamic user;

  @override
  Widget build(BuildContext context) {
    final approvalStatus = '${user.approvalStatus ?? user.workflowApprovalStatus ?? 'pending'}';
    final trainingStatus = '${user.trainingStatus ?? 'not_started'}';
    final approved = approvalStatus == 'approved';
    final trained = trainingStatus == 'completed';

    final steps = [
      _StepData('Profile Submitted', 'Your profile has been submitted for review.',
          true, false, Icons.assignment_turned_in_outlined),
      _StepData('Admin Approval',
          approved ? 'Your profile has been approved.' : 'Waiting for admin to approve your profile.',
          approved, !approved, Icons.verified_user_outlined),
      _StepData('Induction Training',
          trained ? 'Induction completed.' : 'Attend the induction program to unlock access.',
          trained, approved && !trained, Icons.school_outlined),
      _StepData('Dashboard Access', 'Full access to the Athens platform.',
          trained, false, Icons.dashboard_outlined),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Onboarding Status',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
        const SizedBox(height: 16),
        ...steps.asMap().entries.map((entry) {
          final i = entry.key;
          final step = entry.value;
          final isLast = i == steps.length - 1;
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(children: [
              Container(
                width: 32, height: 32,
                decoration: BoxDecoration(
                  color: step.done
                      ? const Color(0xFF2563EB)
                      : step.active
                          ? const Color(0xFFFFFBEB)
                          : const Color(0xFFF1F5F9),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: step.done
                        ? const Color(0xFF2563EB)
                        : step.active
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFFCBD5E1),
                    width: 2,
                  ),
                ),
                child: Icon(step.icon, size: 15,
                    color: step.done
                        ? Colors.white
                        : step.active
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF94A3B8)),
              ),
              if (!isLast)
                Container(width: 2, height: 36,
                    color: step.done ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0)),
            ]),
            const SizedBox(width: 14),
            Expanded(child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 20),
              child: Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SizedBox(height: 6),
                  Text(step.title, style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600,
                    color: step.done
                        ? const Color(0xFF111827)
                        : step.active
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFF64748B),
                  )),
                  const SizedBox(height: 2),
                  Text(step.subtitle,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8))),
                ])),
                if (step.active)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Text('In Progress',
                        style: TextStyle(fontSize: 10, color: Color(0xFFF59E0B), fontWeight: FontWeight.w600)),
                  ),
              ]),
            )),
          ]);
        }),
      ]),
    );
  }
}

class _StepData {
  const _StepData(this.title, this.subtitle, this.done, this.active, this.icon);
  final String title, subtitle;
  final bool done, active;
  final IconData icon;
}

// ── Induction program card ─────────────────────────────────────────────────
class _InductionCard extends StatelessWidget {
  const _InductionCard({
    required this.induction,
    required this.error,
    required this.tokenCtrl,
    required this.attending,
    required this.onAttend,
    required this.onRefresh,
  });
  final Map<String, dynamic>? induction;
  final String? error;
  final TextEditingController tokenCtrl;
  final bool attending;
  final VoidCallback onAttend;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(children: [
          const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 40),
          const SizedBox(height: 10),
          Text(error!, textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFDC2626), fontSize: 13)),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: onRefresh,
              icon: const Icon(Icons.refresh, size: 14), label: const Text('Retry')),
        ]),
      );
    }

    final title = '${induction?['title'] ?? 'Induction Training'}';
    final trainer = '${induction?['trainer'] ?? induction?['conducted_by'] ?? '—'}';
    final date = '${induction?['training_date'] ?? induction?['date'] ?? '—'}';
    final location = '${induction?['location'] ?? '—'}';
    final qrPayload = '${induction?['qr_payload'] ?? induction?['session_token'] ?? ''}';
    final hasQr = qrPayload.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Card header
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.school_outlined, color: Color(0xFF2563EB), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Induction Program',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
            Text(
              induction == null
                  ? 'No induction assigned yet'
                  : 'Scan QR or enter token to complete attendance',
              style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
            ),
          ])),
          IconButton(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh, size: 18, color: Color(0xFF64748B)),
            tooltip: 'Refresh',
          ),
        ]),

        if (induction != null) ...[
          const SizedBox(height: 16),
          const Divider(height: 1, color: Color(0xFFF1F5F9)),
          const SizedBox(height: 14),
          // Program details
          Wrap(spacing: 20, runSpacing: 10, children: [
            _info('Title', title),
            _info('Trainer', trainer),
            _info('Date', date),
            _info('Location', location),
          ]),
          const SizedBox(height: 20),

          // QR code section
          if (hasQr) ...[
            const Text('Training QR Code',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
            const SizedBox(height: 12),
            Center(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: const [BoxShadow(color: Color(0x0A000000), blurRadius: 12)],
                ),
                child: QrImageView(
                  data: qrPayload,
                  version: QrVersions.auto,
                  size: 200,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Show this QR to the trainer or enter the token below',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Row(children: [
                Icon(Icons.info_outline, color: Color(0xFFD97706), size: 18),
                SizedBox(width: 10),
                Expanded(child: Text(
                  'QR code will be available once the trainer activates the session.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF92400E)),
                )),
              ]),
            ),
          ],

          const SizedBox(height: 20),
          // Token input
          const Text('Enter Session Token',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: tokenCtrl,
                decoration: InputDecoration(
                  hintText: 'Paste or type the session token',
                  hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF94A3B8)),
                  prefixIcon: const Icon(Icons.qr_code_scanner, size: 18, color: Color(0xFF64748B)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFD1D5DB))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFFD1D5DB))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Color(0xFF2563EB), width: 2)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: attending ? null : onAttend,
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
                child: attending
                    ? const SizedBox(width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Attend'),
              ),
            ),
          ]),
        ] else ...[
          // No induction assigned
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Column(children: [
              Icon(Icons.hourglass_top_rounded, size: 44, color: Color(0xFF94A3B8)),
              SizedBox(height: 10),
              Text('No Induction Assigned',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
              SizedBox(height: 6),
              Text(
                'Your admin will assign an induction training session. Check back soon.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  Widget _info(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8))),
      Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF1E293B))),
    ],
  );
}

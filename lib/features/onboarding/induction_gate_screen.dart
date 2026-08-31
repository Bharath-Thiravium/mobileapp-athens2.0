import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'qr_launcher_stub.dart'
    if (dart.library.html) 'qr_launcher_web.dart';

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
  bool _backgroundRefresh = false;
  String? _error;
  bool _attending = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    // Wait until AuthProvider has finished restore() so the token is cached
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      if (auth.initialized) {
        _load();
      } else {
        // Poll until initialized (only needed on hard page reload)
        _waitAndLoad();
      }
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _backgroundRefresh = true;
      _load();
    });
  }

  Future<void> _waitAndLoad() async {
    final auth = context.read<AuthProvider>();
    while (mounted && !auth.initialized) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    if (mounted) _load();
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    if (!_backgroundRefresh) setState(() { _loading = true; _error = null; });
    _backgroundRefresh = false;
    try {
      final data = await context.read<AuthProvider>().api.get(
        ApiConstants.inductionAssigned,
        query: {'training_type': 'induction_training', 'assigned_to_me': 'true'},
      );
      // Response is a list — take the first induction_training record
      List<dynamic> list = [];
      if (data is List) {
        list = data;
      } else if (data is Map) {
        if (data['results'] is List) list = data['results'] as List;
        else if (data['data'] is List) list = data['data'] as List;
      }
      final first = list.whereType<Map>().firstOrNull;
      if (mounted) setState(() => _induction = first != null ? Map<String, dynamic>.from(first) : null);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _attendWithQr(String qrRaw) async {
    if (qrRaw.trim().isEmpty) return;
    setState(() => _attending = true);
    try {
      final api = context.read<AuthProvider>().api;

      // Extract training_id from the QR payload JSON
      // QR encodes: {"training_id": 28, "session_token": "...", ...}
      dynamic trainingId;
      try {
        final decoded = jsonDecode(qrRaw.trim());
        if (decoded is Map) trainingId = decoded['training_id'];
      } catch (_) {}
      // Fall back to the loaded induction id
      trainingId ??= _induction?['id'];

      if (trainingId == null) {
        _snack('Training session not found. Please refresh.');
        return;
      }
      final resp = await api.post(
        '/api/training/trainings/$trainingId/verify-qr/',
        body: {
          'qr_payload': qrRaw.trim(),
          'scanned_at': DateTime.now().toUtc().toIso8601String(),
          'device_info': {'platform': 'Flutter'},
        },
      );
      final success = resp is Map &&
          (resp['success'] == true ||
           resp['attendance_marked'] == true ||
           resp['induction_completed'] == true ||
           resp['training_completed'] == true);
      if (success) {
        if (mounted) context.read<AuthProvider>().markInductionComplete();
      } else {
        _snack(resp is Map ? '${resp['message'] ?? 'Verification failed'}' : 'Verification failed');
      }
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _attending = false);
    }
  }

  void _onScanTap() {
    startQrScanner(
      context,
      (data) => _attendWithQr(data),
      (err) => _snack(err),
      () {},
    );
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
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        titleSpacing: 16,
        title: Row(children: [
          Container(
            width: 32, height: 32,
            margin: const EdgeInsets.only(right: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.account_balance_outlined, size: 18, color: Color(0xFFE5B86A)),
          ),
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ATHENS 2.0',
                  style: TextStyle(fontSize: 9, color: Color(0xFF2563EB), fontWeight: FontWeight.w700, height: 1)),
              Text('Induction Training Portal',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF111827), height: 1.3)),
            ],
          ),
        ]),
        actions: [
          // User info chip (wide screens)
          if (MediaQuery.sizeOf(context).width >= 600)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                border: Border.all(color: const Color(0xFFDCE3ED)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${user.name}',
                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, height: 1.2)),
                  Text('ID: ${user.employeeId ?? '—'}',
                      style: const TextStyle(fontSize: 9, color: Color(0xFF64748B), height: 1.2)),
                ]),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text('Approved',
                      style: TextStyle(fontSize: 9, color: Color(0xFF15803D), fontWeight: FontWeight.w700, height: 1)),
                ),
              ]),
            ),
          IconButton(
            onPressed: _loading ? null : _load,
            icon: _loading
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh, color: Color(0xFF475569)),
            tooltip: 'Refresh',
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => auth.logout(),
              icon: const Icon(Icons.logout, size: 14),
              label: const Text('Logout'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: Color(0xFFE2E8F0)),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                    children: [
                      // ── Page title card ─────────────────────────────
                      _Card(child: Row(children: [
                        Container(
                          width: 44, height: 44,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF5A2C),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.menu_book_outlined, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Induction Training',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
                          SizedBox(height: 2),
                          Text('Mark your attendance to unlock full platform access',
                              style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
                        ])),
                      ])),
                      const SizedBox(height: 16),

                      if (_error != null)
                        _Card(child: Column(children: [
                          const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 40),
                          const SizedBox(height: 10),
                          Text(_error!, textAlign: TextAlign.center,
                              style: const TextStyle(color: Color(0xFFDC2626), fontSize: 13)),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh, size: 14),
                            label: const Text('Retry'),
                          ),
                        ]))
                      else if (_induction == null)
                        // ── No training assigned yet ─────────────────
                        _Card(child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Column(children: [
                            const Icon(Icons.schedule_outlined, size: 48, color: Color(0xFF6B7280)),
                            const SizedBox(height: 14),
                            const Text('No Training Assigned Yet',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
                            const SizedBox(height: 8),
                            const Text(
                              'Your administrator will assign a session soon.\nThis page refreshes every 30 seconds.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.5),
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh, size: 14),
                              label: const Text('Refresh Now'),
                            ),
                          ]),
                        ))
                      else
                        // ── Training assigned ────────────────────────
                        _AttendanceCard(
                          induction: _induction!,
                          attending: _attending,
                          onScanTap: _onScanTap,
                        ),

                      const SizedBox(height: 16),

                      // ── Need Help card ───────────────────────────────
                      _Card(child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(Icons.help_outline, size: 15, color: Color(0xFF374151)),
                          SizedBox(width: 6),
                          Text('Need Help?',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
                        ]),
                        SizedBox(height: 8),
                        Text(
                          'Contact your administrator if you have questions about your induction training.',
                          style: TextStyle(fontSize: 12, color: Color(0xFF64748B), height: 1.5),
                        ),
                      ])),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

// ── Attendance Required card ───────────────────────────────────────────────
class _AttendanceCard extends StatelessWidget {
  const _AttendanceCard({
    required this.induction,
    required this.attending,
    required this.onScanTap,
  });
  final Map<String, dynamic> induction;
  final bool attending;
  final VoidCallback onScanTap;

  @override
  Widget build(BuildContext context) {
    final qrPayload = '${induction['qr_payload'] ?? induction['session_token'] ?? ''}';
    final hasQr = qrPayload.isNotEmpty;

    return _Card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Section header
      const Row(children: [
        Icon(Icons.lock_outline, size: 16, color: Color(0xFF374151)),
        SizedBox(width: 8),
        Text('Attendance Required to Unlock Platform',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF111827))),
      ]),
      const SizedBox(height: 16),

      // Details grid
      Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(children: [
          _detailRow('Training',
              '${induction['title'] ?? induction['program_name'] ?? 'Safety'}',
              trailing: _PendingChip()),
          _divider(),
          _detailRow('Date', '${induction['training_date'] ?? induction['date'] ?? '—'}'),
          _divider(),
          _detailRow('Trainer', '${induction['trainer'] ?? induction['conducted_by'] ?? '—'}'),
          _divider(),
          _detailRow('Location', '${induction['location'] ?? '—'}'),
          _divider(),
          _detailRow('Mode', '${induction['mode'] ?? induction['training_mode'] ?? 'Offline'}'),
        ]),
      ),
      const SizedBox(height: 16),

      // QR active / inactive notice
      if (hasQr)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF6EE7B7)),
          ),
          child: const Row(children: [
            Icon(Icons.qr_code_2, color: Color(0xFF059669), size: 20),
            SizedBox(width: 10),
            Expanded(child: Text(
              'QR code is active. Tap "Scan QR Code" below to mark attendance instantly.',
              style: TextStyle(fontSize: 12, color: Color(0xFF065F46), height: 1.4),
            )),
          ]),
        )
      else
        Container(
          padding: const EdgeInsets.all(14),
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
              style: TextStyle(fontSize: 12, color: Color(0xFF92400E), height: 1.4),
            )),
          ]),
        ),

      const SizedBox(height: 20),

      // Scan / Enter token button
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: attending ? null : onScanTap,
          icon: attending
              ? const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.qr_code_scanner, size: 18),
          label: Text(attending ? 'Marking attendance…' : 'Scan QR & Mark Attendance'),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
    ]));
  }

  Widget _detailRow(String label, String value, {Widget? trailing}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
    child: Row(children: [
      SizedBox(
        width: 72,
        child: Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
      ),
      Expanded(
        child: Text(value,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF111827))),
      ),
      if (trailing != null) trailing,
    ]),
  );

  Widget _divider() => const Divider(height: 1, color: Color(0xFFE2E8F0), indent: 14, endIndent: 14);
}

class _PendingChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFBEB),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFFDE68A)),
    ),
    child: const Text('Pending',
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFF59E0B))),
  );
}

// ── Shared card ────────────────────────────────────────────────────────────
class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 10, offset: Offset(0, 4))],
    ),
    child: child,
  );
}

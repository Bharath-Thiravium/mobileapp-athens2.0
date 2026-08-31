import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../providers/auth_provider.dart';
import '../../core/models/domain_models.dart';
import '../../core/network/api_client.dart';
import '../../core/utils/credential_download.dart';

class WorkforceScreen extends StatefulWidget {
  const WorkforceScreen({super.key});
  @override
  State<WorkforceScreen> createState() => _State();
}

class _State extends State<WorkforceScreen> {
  bool loading = true, help = false;
  String? page;
  bool clocking = false;

  List<Map<String, dynamic>> employees = [], attendance = [], leaves = [];
  List<Map<String, dynamic>> pendingApprovals = [];
  Map<String, dynamic>? dashboardData;
  Map<String, dynamic>? todayRecord;
  bool todayLoading = true;

  Timer? _ticker;
  DateTime _now = DateTime.now();

  String _attSearch = '', _attStatus = '';
  String _attDate = _today();

  String _leaveTab = 'my';
  String _leaveStatus = 'all';
  String _leaveSearch = '';
  List<Map<String, dynamic>> myLeaves = [], leaveInbox = [], allLeaves = [];
  List<Map<String, dynamic>> leaveTypes = [];
  String? _leaveLoadError;

  String _empSearch = '';
  final String _employeeStatusFilter = 'all';
  final String _employeeTypeFilter = 'all';
  String _employeeTab = 'employees';
  bool _pendingApprovalsLoading = false;
  String? _pendingApprovalsError;

  final _nameCtrl  = TextEditingController();
  final _codeCtrl  = TextEditingController();
  final _deptCtrl  = TextEditingController();
  final _desigCtrl = TextEditingController();

  bool get _isAdmin =>
      context.read<AuthProvider>().user?.role == UserRole.projectAdmin;

  static String _today() => DateTime.now().toIso8601String().split('T')[0];

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
    load();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _deptCtrl.dispose();
    _desigCtrl.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() => loading = true);
    final api = context.read<AuthProvider>().api;
    final isAdmin = _isAdmin;
    await Future.wait([
      _loadToday(api),
      if (isAdmin) _loadDashboard(api),
      if (!isAdmin) _loadUserAttendance(api),
      _loadLeaves(api),
      if (isAdmin) ...[_loadEmployees(api), _loadPendingApprovals(api)],
    ]);
    if (mounted) setState(() => loading = false);
  }

  Future<void> _loadToday(ApiClient api) async {
    setState(() => todayLoading = true);
    try {
      final d = await api.get('/api/workforce/user-attendance/today/');
      if (mounted) setState(() => todayRecord = d is Map ? Map<String, dynamic>.from(d) : null);
    } catch (_) {
      if (mounted) setState(() => todayRecord = null);
    } finally {
      if (mounted) setState(() => todayLoading = false);
    }
  }

  Future<void> _loadDashboard(ApiClient api) async {
    try {
      final params = '?date=$_attDate'
          '${_attSearch.isNotEmpty ? '&search=$_attSearch' : ''}'
          '${_attStatus.isNotEmpty ? '&status=$_attStatus' : ''}';
      final d = await api.get('/api/workforce/user-attendance/dashboard/$params');
      if (mounted && d is Map) setState(() => dashboardData = Map<String, dynamic>.from(d));
    } catch (_) {}
  }

  Future<void> _loadUserAttendance(ApiClient api) async {
    try {
      attendance = _parseList(await api.get('/api/workforce/attendance/'));
    } catch (_) { attendance = []; }
  }

  Future<void> _loadLeaves(ApiClient api) async {
    final isAdmin = _isAdmin;
    ApiException? myRequestError;
    Future<dynamic> safelyGet(String path, {bool isMyRequests = false}) async {
      try {
        return await api.get(path);
      } on ApiException catch (e) {
        if (isMyRequests) myRequestError = e;
        return null;
      }
    }
    final results = await Future.wait([
      safelyGet('/api/workforce/leave-requests/?my=true', isMyRequests: true),
      safelyGet('/api/workforce/leave-types/'),
      safelyGet('/api/workforce/leave-requests/'),
      if (isAdmin) safelyGet('/api/workforce/leave-requests/inbox/'),
    ]);
    myLeaves   = _parseList(results[0]);
    leaveTypes = _parseList(results[1]);
    allLeaves  = _parseList(results[2]);
    if (isAdmin && results.length > 3) leaveInbox = _parseList(results[3]);
    leaves = myLeaves;
    _leaveLoadError = myRequestError?.message;
  }

  Future<void> _loadEmployees(ApiClient api) async {
    try {
      employees = _parseList(await api.get('/api/workforce/employees/'));
    } catch (_) { employees = []; }
  }

  /// Same project-admin API used by the web Employee Management page.
  Future<void> _loadPendingApprovals(ApiClient api) async {
    if (mounted) {
      setState(() {
        _pendingApprovalsLoading = true;
        _pendingApprovalsError = null;
      });
    }
    try {
      final data = await api.get('/api/auth/projectadmin/approvals/');
      pendingApprovals = _parseList(data);
    } on ApiException catch (error) {
      pendingApprovals = [];
      _pendingApprovalsError = error.message;
    } catch (_) {
      pendingApprovals = [];
      _pendingApprovalsError = 'Unable to load pending approvals. Please try again.';
    } finally {
      if (mounted) setState(() => _pendingApprovalsLoading = false);
    }
  }

  List<Map<String, dynamic>> _parseList(dynamic d) {
    if (d == null) return [];
    if (d is Map && d['data'] != null) d = d['data'];
    final raw = d is List ? d : (d is Map && d['results'] is List ? d['results'] as List : <dynamic>[]);
    return raw
        .whereType<Map>()
        .map<Map<String, dynamic>>((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  int _count(List<Map<String, dynamic>> r, String v) =>
      r.where((e) => '${e['status']}'.toLowerCase().contains(v)).length;

  @override
  Widget build(BuildContext context) {
    final isAdmin = context.watch<AuthProvider>().user?.role == UserRole.projectAdmin;
    if (page == 'attendance') return _attendance();
    if (page == 'leave')      return _leave();
    if (page == 'employees' && isAdmin) return _employees();
    if (page == 'profiles'  && isAdmin) return _profiles();

    final dash = dashboardData?['summary'] as Map? ?? {};
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(18), children: [
        const Text('HR, Attendance & Leave Management · Real-time tracking and analytics',
            style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        const SizedBox(height: 14),
        InkWell(
          onTap: () => setState(() => help = !help),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 15),
            decoration: _box(),
            child: Row(children: [
              Icon(help ? Icons.keyboard_arrow_down : Icons.chevron_right, size: 17),
              const SizedBox(width: 5),
              const Icon(Icons.info_outline, size: 14),
              const SizedBox(width: 7),
              const Text('How to use this page',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
        if (help)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _box(),
            child: Text(isAdmin
                ? 'Manage employee profiles, attendance, leave and employee records.'
                : 'Track attendance and manage leave requests.'),
          ),
        const SizedBox(height: 14),
        if (loading)
          const Center(child: CircularProgressIndicator())
        else
          LayoutBuilder(builder: (_, s) {
            final w = s.maxWidth > 760 ? (s.maxWidth - 30) / 4 : (s.maxWidth - 10) / 2;
            final total      = (dash['total']       as num?)?.toInt() ?? (isAdmin ? employees.length : 0);
            final present    = (dash['present']     as num?)?.toInt() ?? _count(attendance, 'present');
            final absent     = (dash['absent']      as num?)?.toInt() ?? _count(attendance, 'absent');
            final late       = (dash['late']        as num?)?.toInt() ?? _count(attendance, 'late');
            final halfDay    = (dash['half_day']    as num?)?.toInt() ?? 0;
            final checkedOut = (dash['checked_out'] as num?)?.toInt() ?? 0;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              if (isAdmin) _metric('Total Employees', total, Icons.people_outline, Colors.blue, w),
              _metric('Present', present, Icons.check_circle_outline, Colors.green, w),
              _metric('Absent', absent, Icons.cancel_outlined, Colors.red, w),
              _metric('Late', late, Icons.schedule, Colors.orange, w),
              if (isAdmin) _metric('Half Day', halfDay, Icons.timelapse, Colors.purple, w),
              if (isAdmin) _metric('Checked Out', checkedOut, Icons.logout, Colors.blueGrey, w),
              _metric('Pending Leave', _count(myLeaves, 'pending'), Icons.assignment_outlined, Colors.deepOrange, w),
            ]);
          }),
        const SizedBox(height: 18),
        const Text('Workforce Modules', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (_, s) {
          final w = s.maxWidth > 800
              ? (s.maxWidth - 20) / 3
              : s.maxWidth > 520 ? (s.maxWidth - 10) / 2 : s.maxWidth;
          return Wrap(spacing: 10, runSpacing: 10, children: [
            if (isAdmin)
              _module('Profile Management', 'Employee profiles', Icons.people_outline, Colors.blue, w),
            _module('Attendance', 'Clock in/out & history', Icons.calendar_month_outlined, Colors.green, w),
            _module('Leave Management', 'Leave request & approval', Icons.assignment_outlined, Colors.deepPurple, w),
            if (isAdmin)
              _module('Employee Management', 'Manage employees', Icons.badge_outlined, Colors.teal, w),
          ]);
        }),
      ]),
    );
  }

  Widget _metric(String t, dynamic v, IconData i, Color c, double w) => Container(
      width: w, height: 100, padding: const EdgeInsets.all(14), decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(t, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)))),
          Icon(i, size: 17, color: c),
        ]),
        const Spacer(),
        Text('$v', style: TextStyle(fontSize: 18, color: c)),
      ]));

  Widget _module(String t, String s, IconData i, Color c, double w) => InkWell(
      onTap: () {
        if (t == 'Profile Management')  setState(() => page = 'profiles');
        if (t == 'Attendance')          setState(() => page = 'attendance');
        if (t == 'Leave Management')    setState(() => page = 'leave');
        if (t == 'Employee Management') setState(() => page = 'employees');
      },
      child: Container(
          width: w, height: 90, padding: const EdgeInsets.all(14), decoration: _box(),
          child: Row(children: [
            Container(
                width: 39, height: 39,
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6)),
                child: Icon(i, color: Colors.white, size: 20)),
            const SizedBox(width: 12),
            Expanded(child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  const SizedBox(height: 3),
                  Text(s, style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
                ])),
          ])));

  // ── PROFILES ────────────────────────────────────────────────────────────────
  Widget _profiles() {
    final active = employees.where((e) => '${e['status'] ?? ''}'.toLowerCase() == 'active').length;
    final filtered = employees.where((e) =>
        _empSearch.isEmpty ||
        '${e['full_name'] ?? e['name'] ?? ''}'.toLowerCase().contains(_empSearch.toLowerCase()) ||
        '${e['employee_code'] ?? ''}'.toLowerCase().contains(_empSearch.toLowerCase()))
        .toList();
    return ListView(padding: const EdgeInsets.all(18), children: [
      _pageHeader('Profile Management', 'Manage employee profiles', Icons.person_outline),
      const SizedBox(height: 16),
      LayoutBuilder(builder: (_, s) {
        final w = s.maxWidth >= 600 ? (s.maxWidth - 20) / 3 : s.maxWidth;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          _metric('Total', employees.length, Icons.badge_outlined, Colors.blue, w),
          _metric('Active', active, Icons.check_circle_outline, Colors.green, w),
          _metric('Inactive', employees.length - active, Icons.cancel_outlined, Colors.orange, w),
        ]);
      }),
      const SizedBox(height: 14),
      TextField(
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search...', isDense: true),
        onChanged: (v) => setState(() => _empSearch = v),
      ),
      const SizedBox(height: 10),
      _boxWrap(
        child: Padding(
        padding: const EdgeInsets.all(14),
        child: filtered.isEmpty
            ? const Padding(padding: EdgeInsets.all(24), child: Text('No profiles found.', textAlign: TextAlign.center))
            : ListView.separated(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final e = filtered[i];
                  return ListTile(
                    dense: true,
                    onTap: () => _showEmployeeDetails(e),
                    leading: CircleAvatar(child: Text(_initials(e))),
                    title: Text('${e['full_name'] ?? e['name'] ?? 'Employee'}'),
                    subtitle: Text('${e['employee_code'] ?? ''} · ${e['department_name'] ?? e['department'] ?? ''}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      _chip('${e['status'] ?? ''}'),
                      IconButton(icon: const Icon(Icons.visibility_outlined, size: 17), onPressed: () => _showEmployeeDetails(e)),
                    ]),
                  );
                }),
        ),
      ),
    ]);
  }

  Widget _attendance() {
    final isAdmin = context.read<AuthProvider>().user?.role == UserRole.projectAdmin;
    return isAdmin ? _adminAttendance() : _userAttendance();
  }

  Widget _userAttendance() {
    final rec        = todayRecord;
    final checkedIn  = rec != null && rec['check_in_time'] != null;
    final checkedOut = rec != null && rec['check_out_time'] != null;
    final status     = rec?['status'] as String? ?? '';
    String? workHours;
    if (checkedIn && checkedOut) {
      final inP  = (rec['check_in_time']  as String).split(':').map(int.parse).toList();
      final outP = (rec['check_out_time'] as String).split(':').map(int.parse).toList();
      final m = (outP[0] * 60 + outP[1]) - (inP[0] * 60 + inP[1]);
      if (m > 0) workHours = '${m ~/ 60}h ${m % 60}m';
    }
    final timeStr = '${_now.hour.toString().padLeft(2,'0')}:${_now.minute.toString().padLeft(2,'0')}:${_now.second.toString().padLeft(2,'0')}';
    return ListView(padding: const EdgeInsets.all(18), children: [
      _pageHeader('My Attendance', 'Your attendance tracking', Icons.access_time),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(20), decoration: _box(),
        child: Column(children: [
          Text(timeStr, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, fontFamily: 'monospace')),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.calendar_today, size: 13, color: Color(0xFF64748B)),
            const SizedBox(width: 4),
            Text(_today(), style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
          ]),
          if (context.read<AuthProvider>().user?.name != null) ...[
            const SizedBox(height: 6),
            Text('👤 ${context.read<AuthProvider>().user!.name}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF6366F1), fontWeight: FontWeight.w600)),
          ],
        ]),
      ),
      const SizedBox(height: 14),
      if (todayLoading)
        const Center(child: CircularProgressIndicator())
      else ...[
        if (checkedIn)
          Container(
            padding: const EdgeInsets.all(16), decoration: _box(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text("Today's Status", style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                const Spacer(),
                _chip(status),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: _infoBox('Check-In', rec['check_in_time'] ?? '—', Colors.green)),
                const SizedBox(width: 10),
                Expanded(child: _infoBox('Check-Out', checkedOut ? rec['check_out_time'] : '—', checkedOut ? Colors.blue : Colors.grey)),
              ]),
              if (workHours != null) ...[
                const SizedBox(height: 10),
                Row(children: [
                  const Icon(Icons.check_circle_outline, size: 15, color: Colors.green),
                  const SizedBox(width: 6),
                  const Text('Work hours: ', style: TextStyle(fontSize: 12)),
                  Text(workHours, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                ]),
              ],
            ]),
          ),
        const SizedBox(height: 14),
        if (!checkedIn)
          SizedBox(width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: clocking ? null : _clockIn,
              icon: clocking ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.location_on, size: 18),
              label: Text(clocking ? 'Getting location…' : 'Mark Attendance'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1), foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            )),
        if (checkedIn && !checkedOut)
          SizedBox(width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: clocking ? null : _clockOut,
              icon: clocking ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.logout, size: 18),
              label: Text(clocking ? 'Getting location…' : 'Clock Out'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            )),
        if (checkedIn && checkedOut)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(14)),
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.check_circle, color: Colors.green, size: 20),
              SizedBox(width: 8),
              Text('Attendance Complete for Today', style: TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        const SizedBox(height: 16),
        _boxWrap(
          child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Attendance History (Last 30 Days)', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(height: 10),
            attendance.isEmpty
                ? const Padding(padding: EdgeInsets.all(16), child: Text('No records found.', textAlign: TextAlign.center))
                : ListView.separated(
                    shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                    itemCount: attendance.take(30).length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final r = attendance[i];
                      final s = '${r['status'] ?? ''}';
                      return ListTile(
                        dense: true,
                        leading: Icon(Icons.circle, size: 10, color: s.contains('present') ? Colors.green : s.contains('late') ? Colors.orange : Colors.red),
                        title: Text('${r['date'] ?? r['attendance_date'] ?? ''}', style: const TextStyle(fontSize: 12)),
                        subtitle: Text('In: ${r['check_in_time'] ?? '--'}  Out: ${r['check_out_time'] ?? '--'}', style: const TextStyle(fontSize: 10)),
                        trailing: _chip(s),
                      );
                    }),
          ]),
        )),
      ],

    ]);
  }

  Widget _adminAttendance() {
    final api     = context.read<AuthProvider>().api;
    final summary = dashboardData?['summary'] as Map? ?? {};
    final rawRecs = dashboardData?['records'];
    final allRecs = rawRecs is List ? rawRecs.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
    final seen    = <dynamic>{};
    final records = allRecs.where((r) { final id = r['employee_id']; if (seen.contains(id)) return false; seen.add(id); return true; }).toList();
    final kpis = [
      ('Total', (summary['total'] as num?)?.toInt() ?? 0, Icons.people_outline, Colors.blue),
      ('Present', (summary['present'] as num?)?.toInt() ?? 0, Icons.check_circle_outline, Colors.green),
      ('Absent', (summary['absent'] as num?)?.toInt() ?? 0, Icons.cancel_outlined, Colors.red),
      ('Late', (summary['late'] as num?)?.toInt() ?? 0, Icons.schedule, Colors.orange),
      ('Half Day', (summary['half_day'] as num?)?.toInt() ?? 0, Icons.timelapse, Colors.purple),
      ('Checked Out', (summary['checked_out'] as num?)?.toInt() ?? 0, Icons.logout, Colors.blueGrey),
    ];
    return ListView(padding: const EdgeInsets.all(18), children: [
      Row(children: [
        IconButton(onPressed: () => setState(() => page = null), icon: const Icon(Icons.arrow_back)),
        const Icon(Icons.access_time),
        const SizedBox(width: 8),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Attendance Dashboard', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          Text('Real-time employee attendance overview', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        ])),
        IconButton(
          onPressed: loading ? null : () async { await _loadDashboard(api); setState(() {}); },
          icon: loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.refresh),
        ),
      ]),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          _dateBtn('Today', () { setState(() => _attDate = _today()); _loadDashboard(api); }),
          const SizedBox(width: 6),
          _dateBtn('Yesterday', () { final d = DateTime.now().subtract(const Duration(days: 1)); setState(() => _attDate = d.toIso8601String().split('T')[0]); _loadDashboard(api); }),
          const SizedBox(width: 6),
          _dateBtn('This Week', () { final d = DateTime.now(); final mon = d.subtract(Duration(days: d.weekday - 1)); setState(() => _attDate = mon.toIso8601String().split('T')[0]); _loadDashboard(api); }),
          const SizedBox(width: 6),
          _dateBtn('This Month', () { final d = DateTime.now(); setState(() => _attDate = '${d.year}-${d.month.toString().padLeft(2,'0')}-01'); _loadDashboard(api); }),
          const SizedBox(width: 6),
          InkWell(
            onTap: () async {
              final p = await showDatePicker(context: context, initialDate: DateTime.tryParse(_attDate) ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime.now());
              if (p != null && mounted) { setState(() => _attDate = p.toIso8601String().split('T')[0]); await _loadDashboard(api); }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(8), color: Colors.white),
              child: Row(children: [const Icon(Icons.calendar_today, size: 14), const SizedBox(width: 6), Text(_attDate, style: const TextStyle(fontSize: 12))]),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (_, s) {
        final w = s.maxWidth > 600 ? (s.maxWidth - 50) / 6 : (s.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: kpis.map((k) => _metric(k.$1, k.$2, k.$3, k.$4, w)).toList());
      }),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (_, s) {
        final wide = s.maxWidth > 500;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          SizedBox(width: wide ? s.maxWidth - 160 : s.maxWidth,
            child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search employee…', isDense: true), onChanged: (v) { _attSearch = v; _loadDashboard(api); })),
          SizedBox(width: wide ? 140 : s.maxWidth,
            child: DropdownButtonFormField<String>(
              initialValue: _attStatus.isEmpty ? '' : _attStatus,
              isExpanded: true,
              decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
              items: const [
                DropdownMenuItem(value: '', child: Text('All Status')),
                DropdownMenuItem(value: 'present', child: Text('Present')),
                DropdownMenuItem(value: 'late', child: Text('Late')),
                DropdownMenuItem(value: 'half_day', child: Text('Half Day')),
                DropdownMenuItem(value: 'absent', child: Text('Absent')),
                DropdownMenuItem(value: 'checked_out', child: Text('Checked Out')),
                DropdownMenuItem(value: 'not_marked', child: Text('Not Marked')),
              ],
              onChanged: (v) { _attStatus = v ?? ''; _loadDashboard(api); },
            )),
        ]);
      }),
      const SizedBox(height: 14),
      _adminSelfPanel(),
      const SizedBox(height: 14),
      _boxWrap(
        child: Padding(
        padding: const EdgeInsets.all(14),
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : records.isEmpty
                ? Padding(padding: const EdgeInsets.all(24), child: Text('No employees for $_attDate.', textAlign: TextAlign.center))
                : ListView.separated(
                    shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                    itemCount: records.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final r = records[i];
                      final s = '${r['status'] ?? 'not_marked'}';
                      return ListTile(
                        dense: true,
                        leading: const CircleAvatar(radius: 16, child: Icon(Icons.person_outline, size: 16)),
                        title: Text('${r['name'] ?? r['employee_name'] ?? 'Employee'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${r['department'] ?? ''}  ${r['designation'] ?? ''}', style: const TextStyle(fontSize: 10)),
                          Text('In: ${r['check_in_time'] ?? '--'}  Out: ${r['check_out_time'] ?? '--'}', style: const TextStyle(fontSize: 10)),
                        ]),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          _chip(s),
                          const SizedBox(width: 4),
                          PopupMenuButton<String>(
                            iconSize: 18,
                            onSelected: (action) => _adminAttAction(action, r),
                            itemBuilder: (_) => [
                              if (r['check_in_time'] == null) const PopupMenuItem(value: 'checkin', child: Text('Check In')),
                              if (r['check_in_time'] != null && r['check_out_time'] == null) const PopupMenuItem(value: 'checkout', child: Text('Check Out')),
                              const PopupMenuItem(value: 'override', child: Text('Override')),
                              const PopupMenuItem(value: 'history', child: Text('View History')),
                            ],
                          ),
                        ]),
                      );
                    }),
      )),
    ]);
  }

  Widget _adminSelfPanel() {
    final rec        = todayRecord;
    final checkedIn  = rec != null && rec['check_in_time'] != null;
    final checkedOut = rec != null && rec['check_out_time'] != null;
    final status     = rec?['status'] as String? ?? 'not_marked';
    String? wh;
    if (checkedIn && checkedOut) {
      final inP  = (rec['check_in_time']  as String).split(':').map(int.parse).toList();
      final outP = (rec['check_out_time'] as String).split(':').map(int.parse).toList();
      final m = (outP[0] * 60 + outP[1]) - (inP[0] * 60 + inP[1]);
      if (m > 0) wh = '${m ~/ 60}h ${m % 60}m';
    }
    final t = '${_now.hour.toString().padLeft(2,'0')}:${_now.minute.toString().padLeft(2,'0')}:${_now.second.toString().padLeft(2,'0')}';
    return Container(
      padding: const EdgeInsets.all(16), decoration: _box(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.access_time, size: 16, color: Color(0xFF6366F1)),
          const SizedBox(width: 6),
          const Text('My Attendance', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF6366F1))),
          const Spacer(),
          Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'monospace')),
        ]),
        const SizedBox(height: 12),
        if (todayLoading)
          const Center(child: CircularProgressIndicator())
        else ...[
          Row(children: [
            Expanded(child: _infoBox('Check-In', rec?['check_in_time'] ?? '—', Colors.green)),
            const SizedBox(width: 8),
            Expanded(child: _infoBox('Check-Out', checkedOut ? rec['check_out_time'] : '—', checkedOut ? Colors.blue : Colors.grey)),
            const SizedBox(width: 8),
            Expanded(child: _infoBox('Status', _statusLabel(status), _statusColor(status))),
            const SizedBox(width: 8),
            Expanded(child: _infoBox('Hours', wh ?? '—', Colors.teal)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            if (!checkedIn) Expanded(child: ElevatedButton.icon(
              onPressed: clocking ? null : _clockIn,
              icon: const Icon(Icons.location_on, size: 16),
              label: Text(clocking ? 'Processing…' : 'Clock In'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6366F1), foregroundColor: Colors.white),
            )),
            if (checkedIn && !checkedOut) ...[
              const SizedBox(width: 8),
              Expanded(child: ElevatedButton.icon(
                onPressed: clocking ? null : _clockOut,
                icon: const Icon(Icons.logout, size: 16),
                label: Text(clocking ? 'Processing…' : 'Clock Out'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
              )),
            ],
            if (checkedIn && checkedOut)
              const Expanded(child: Text('Attendance complete for today.', style: TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
          ]),
        ],
      ]),
    );
  }

  Future<void> _adminAttAction(String action, Map<String, dynamic> record) async {
    final api   = context.read<AuthProvider>().api;
    final empId = record['employee_id'];
    final now   = TimeOfDay.now();
    final t     = '${now.hour.toString().padLeft(2,'0')}:${now.minute.toString().padLeft(2,'0')}';
    try {
      if (action == 'history')  { _showHistoryModal(record); return; }
      if (action == 'override') { _showOverrideDialog(record); return; }
      if (action == 'checkin') {
        await api.post('/api/workforce/user-attendance/admin_checkin/', body: {'employee_id': empId, 'date': _attDate, 'check_in_time': t});
        _snack('Checked in ${record['name'] ?? ''}');
      } else if (action == 'checkout') {
        await api.post('/api/workforce/user-attendance/admin_checkout/', body: {'employee_id': empId, 'date': _attDate, 'check_out_time': t});
        _snack('Checked out ${record['name'] ?? ''}');
      }
      await _loadDashboard(api);
      if (mounted) setState(() {});
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
  }

  void _showHistoryModal(Map<String, dynamic> record) {
    final api      = context.read<AuthProvider>().api;
    final empId    = record['employee_id'] ?? record['id'];
    final name     = record['name'] ?? record['employee_name'] ?? 'Employee';
    final end      = DateTime.now();
    final start    = end.subtract(const Duration(days: 30));
    final startStr = start.toIso8601String().split('T')[0];
    final endStr   = end.toIso8601String().split('T')[0];
    showModalBottomSheet(
      context: context, isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => DraggableScrollableSheet(
        expand: false, initialChildSize: 0.7, maxChildSize: 0.95,
        builder: (ctx, ctrl) => Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 8, 8),
            child: Row(children: [
              const Icon(Icons.history, color: Color(0xFF6366F1)),
              const SizedBox(width: 8),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Attendance History — $name', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const Text('Last 30 days', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
              ])),
              IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close)),
            ]),
          ),
          const Divider(height: 1),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: api.get('/api/workforce/user-attendance/history/?employee_id=$empId&start=$startStr&end=$endStr').then((d) => _parseList(d)),
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                final list = snap.data ?? [];
                if (list.isEmpty) return const Center(child: Text('No attendance history found.'));
                return ListView.separated(
                  controller: ctrl, padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final r = list[i];
                    final s = '${r['status'] ?? ''}';
                    return ListTile(
                      dense: true,
                      title: Text('${r['date'] ?? ''}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      subtitle: Text('In: ${r['check_in_time'] ?? '--'}  Out: ${r['check_out_time'] ?? '--'}', style: const TextStyle(fontSize: 10)),
                      trailing: _chip(s),
                    );
                  },
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(child: OutlinedButton.icon(
                onPressed: () => _downloadMonthlyReport(empId, name),
                icon: const Icon(Icons.download, size: 16),
                label: const Text('Download Monthly Report'),
              )),
              const SizedBox(width: 10),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
            ]),
          ),
        ]),
      ),
    );
  }

  void _showOverrideDialog(Map<String, dynamic> record) {
    final api     = context.read<AuthProvider>().api;
    String sel    = '${record['status'] ?? 'present'}';
    final inCtrl  = TextEditingController(text: record['check_in_time']  ?? '09:00');
    final outCtrl = TextEditingController(text: record['check_out_time'] ?? '');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Override — ${record['name'] ?? record['employee_name'] ?? ''}'),
        content: StatefulBuilder(builder: (ctx, setSt) => Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            initialValue: sel,
            items: const [
              DropdownMenuItem(value: 'present',     child: Text('Present')),
              DropdownMenuItem(value: 'absent',      child: Text('Absent')),
              DropdownMenuItem(value: 'late',        child: Text('Late')),
              DropdownMenuItem(value: 'half_day',    child: Text('Half Day')),
              DropdownMenuItem(value: 'checked_out', child: Text('Checked Out')),
            ],
            onChanged: (v) => setSt(() => sel = v ?? sel),
          ),
          const SizedBox(height: 8),
          TextField(controller: inCtrl,  decoration: const InputDecoration(labelText: 'Check-in (HH:mm)')),
          const SizedBox(height: 8),
          TextField(controller: outCtrl, decoration: const InputDecoration(labelText: 'Check-out (HH:mm, optional)')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              try {
                await api.post('/api/workforce/user-attendance/admin_checkin/', body: {
                  'employee_id': record['employee_id'], 'date': _attDate,
                  'check_in_time': inCtrl.text.trim(),
                  if (outCtrl.text.trim().isNotEmpty) 'check_out_time': outCtrl.text.trim(),
                });
                _snack('Attendance corrected for ${record['name'] ?? ''}');
                await _loadDashboard(api);
                if (mounted) setState(() {});
              } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // ── LEAVE ───────────────────────────────────────────────────────────────────
  Widget _leave() {
    final isAdmin = _isAdmin;
    final tabs = ['my', if (isAdmin) 'inbox', if (isAdmin) 'all'];
    List<Map<String, dynamic>> src;
    if (_leaveTab == 'inbox') {
      src = leaveInbox;
    } else if (_leaveTab == 'all') src = allLeaves;
    else src = myLeaves;
    final filtered = src.where((l) {
      final matchStatus = _leaveStatus == 'all' || '${l['status']}'.toLowerCase() == _leaveStatus;
      final matchSearch = _leaveSearch.isEmpty ||
          '${l['employee_name'] ?? l['name'] ?? ''}'.toLowerCase().contains(_leaveSearch.toLowerCase()) ||
          '${l['leave_type_name'] ?? l['leave_type'] ?? ''}'.toLowerCase().contains(_leaveSearch.toLowerCase());
      return matchStatus && matchSearch;
    }).toList();

    return ListView(padding: const EdgeInsets.all(18), children: [
      Row(children: [
        IconButton(onPressed: () => setState(() => page = null), icon: const Icon(Icons.arrow_back, size: 21)),
        const Icon(Icons.assignment_outlined, size: 21),
        const SizedBox(width: 9),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Leave Management', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          Text('Leave requests & approvals', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
        ])),
        ElevatedButton.icon(
          onPressed: _showLeaveRequestDialog,
          icon: const Icon(Icons.add, size: 15),
          label: const Text('Apply Leave'),
          style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white,
              minimumSize: const Size(0, 34), textStyle: const TextStyle(fontSize: 12)),
        ),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: tabs.map((t) {
        final selected = _leaveTab == t;
        return InkWell(
          borderRadius: BorderRadius.circular(7), onTap: () => setState(() => _leaveTab = t),
          child: Container(
            height: 32, padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: selected ? const Color(0xFFE0E7FF) : Colors.white,
              border: Border.all(color: selected ? const Color(0xFFE0E7FF) : const Color(0xFFCBD5E1)),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (selected) ...[const Icon(Icons.check, size: 15, color: Color(0xFF475569)), const SizedBox(width: 7)],
              Text(t == 'my' ? 'My Requests' : t == 'inbox' ? 'Approval Inbox' : 'All Requests',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
            ]),
          ),
        );
      }).toList()),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (_, constraints) => Wrap(spacing: 8, runSpacing: 8, children: [
        SizedBox(
          width: constraints.maxWidth >= 460 ? constraints.maxWidth - 100 : constraints.maxWidth,
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search…', isDense: true),
            onChanged: (v) => setState(() => _leaveSearch = v),
          )),
        SizedBox(
          width: constraints.maxWidth >= 460 ? 92 : constraints.maxWidth,
          child: DropdownButtonFormField<String>(
            initialValue: _leaveStatus,
            isExpanded: true,
            decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
            items: const [
              DropdownMenuItem(value: 'all',      child: Text('All')),
              DropdownMenuItem(value: 'pending',  child: Text('Pending')),
              DropdownMenuItem(value: 'approved', child: Text('Approved')),
              DropdownMenuItem(value: 'rejected', child: Text('Rejected')),
            ],
            onChanged: (v) => setState(() => _leaveStatus = v ?? 'all'),
          )),
      ])),
      const SizedBox(height: 10),
      _boxWrap(
        child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 88),
        child: Padding(
        padding: const EdgeInsets.all(14),
        child: _leaveLoadError != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.error_outline, color: Color(0xFFDC2626)),
                const SizedBox(height: 8),
                Text(_leaveLoadError!, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Color(0xFFDC2626))),
                TextButton(onPressed: load, child: const Text('Retry')),
              ]))
            : filtered.isEmpty
                ? const Center(child: Text('No leave requests found.',
                    style: TextStyle(fontSize: 13, color: Color(0xFF52525B))))
                : ListView.separated(
                    shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final l = filtered[i];
                      final s = '${l['status'] ?? ''}';
                      return ListTile(
                        dense: true,
                        leading: const CircleAvatar(radius: 16, child: Icon(Icons.person_outline, size: 16)),
                        title: Text('${l['employee_name'] ?? l['name'] ?? 'Employee'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        subtitle: Text('${l['leave_type_name'] ?? l['leave_type'] ?? ''}  ${l['start_date'] ?? ''} → ${l['end_date'] ?? ''}', style: const TextStyle(fontSize: 10)),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          _chip(s),
                          if (isAdmin && s == 'pending') ...[
                            const SizedBox(width: 4),
                            IconButton(icon: const Icon(Icons.check, size: 16, color: Colors.green), onPressed: () => _approveLeave(l)),
                            IconButton(icon: const Icon(Icons.close, size: 16, color: Colors.red), onPressed: () => _rejectLeave(l)),
                          ],
                        ]),
                      );
                    }),
        ))),
    ]);
  }

  Future<void> _approveLeave(Map<String, dynamic> l) async {
    final api = context.read<AuthProvider>().api;
    try {
      await api.post('/api/workforce/leave-requests/${l['id']}/approve/', body: {});
      await _loadLeaves(api);
      if (mounted) setState(() {});
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
  }

  Future<void> _rejectLeave(Map<String, dynamic> l) async {
    final api = context.read<AuthProvider>().api;
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reject Leave'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Reason (optional)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Reject')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await api.post('/api/workforce/leave-requests/${l['id']}/reject/', body: {'reason': ctrl.text.trim()});
      await _loadLeaves(api);
      if (mounted) setState(() {});
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
  }

  void _showLeaveRequestDialog() {
    final api = context.read<AuthProvider>().api;
    List<Map<String, dynamic>> dialogTypes = List.of(leaveTypes);
    bool fetchedOnce = false;
    bool typesError = false;
    String? typeId;
    DateTime? start, end;
    final reasonCtrl  = TextEditingController();
    final contactCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    String dateLabel(DateTime? date) => date == null
        ? 'dd-mm-yyyy'
        : '${date.day.toString().padLeft(2,'0')}-${date.month.toString().padLeft(2,'0')}-${date.year}';

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(builder: (ctx, setSt) {
        if (!fetchedOnce) {
          fetchedOnce = true;
          api.get('/api/workforce/leave-types/').then((d) {
            final f = _parseList(d);
            if (f.isNotEmpty) {
              leaveTypes = f;
              setSt(() { dialogTypes = f; typesError = false; });
            } else if (dialogTypes.isEmpty) {
              setSt(() => typesError = true);
            }
          }).catchError((_) {
            if (dialogTypes.isEmpty) setSt(() => typesError = true);
          });
        }
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 750),
            child: Form(
              key: formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 12, 14),
                  child: Row(children: [
                    const Icon(Icons.calendar_month_outlined, size: 20, color: Color(0xFF64748B)),
                    const SizedBox(width: 10),
                    const Expanded(child: Text('Request Leave', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                    IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close, size: 18)),
                  ]),
                ),
                const Divider(height: 1),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Leave Type *', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      typesError
                          ? Row(children: [
                              const Icon(Icons.error_outline, size: 16, color: Colors.red),
                              const SizedBox(width: 8),
                              const Expanded(child: Text('Failed to load leave types', style: TextStyle(fontSize: 12, color: Colors.red))),
                              TextButton(
                                onPressed: () {
                                  setSt(() { typesError = false; fetchedOnce = false; });
                                },
                                child: const Text('Retry'),
                              ),
                            ])
                          : dialogTypes.isEmpty
                          ? const Row(children: [
                              SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                              SizedBox(width: 10),
                              Text('Loading leave types…', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            ])
                          : DropdownButtonFormField<String>(
                              initialValue: typeId,
                              isExpanded: true,
                              decoration: const InputDecoration(hintText: 'Select Leave Type'),
                              items: dialogTypes.map((t) => DropdownMenuItem(
                                  value: '${t['id']}',
                                  child: Text('${t['name']}'))).toList(),
                              validator: (v) => v == null ? 'Select a leave type' : null,
                              onChanged: (v) => setSt(() => typeId = v),
                            ),
                      const SizedBox(height: 16),
                      LayoutBuilder(builder: (_, constraints) {
                        Widget dateField(String label, DateTime? value, ValueChanged<DateTime> onSelected) =>
                            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('$label *', style: const TextStyle(fontWeight: FontWeight.w600)),
                              const SizedBox(height: 7),
                              InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                      context: ctx,
                                      initialDate: value ?? DateTime.now(),
                                      firstDate: DateTime(2020),
                                      lastDate: DateTime(2035));
                                  if (picked != null) onSelected(picked);
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(suffixIcon: Icon(Icons.calendar_today_outlined, size: 16)),
                                  child: Text(dateLabel(value),
                                      style: TextStyle(color: value == null ? const Color(0xFF94A3B8) : null)),
                                ),
                              ),
                            ]);
                        final startField = dateField('Start Date', start, (d) => setSt(() => start = d));
                        final endField   = dateField('End Date',   end,   (d) => setSt(() => end   = d));
                        return constraints.maxWidth >= 520
                            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Expanded(child: startField), const SizedBox(width: 12), Expanded(child: endField)])
                            : Column(children: [startField, const SizedBox(height: 14), endField]);
                      }),
                      const SizedBox(height: 16),
                      const Text('Reason for Leave *', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(
                        controller: reasonCtrl, maxLines: 4,
                        decoration: const InputDecoration(hintText: 'Please provide a detailed reason...'),
                        validator: (v) => v == null || v.trim().isEmpty ? 'Enter a reason for leave' : null,
                      ),
                      const SizedBox(height: 16),
                      const Text('Emergency Contact (Optional)', style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 7),
                      TextFormField(controller: contactCtrl, keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(hintText: 'Phone number')),
                    ]),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                      onPressed: () async {
                        if (dialogTypes.isEmpty) { _snack('Leave types not loaded yet. Please wait.'); return; }
                        if (!(formKey.currentState?.validate() ?? false) || start == null || end == null) {
                          if (start == null || end == null) _snack('Select both start and end dates.');
                          return;
                        }
                        if (end!.isBefore(start!)) { _snack('End date must be after start date.'); return; }
                        Navigator.pop(ctx);
                        try {
                          await api.post('/api/workforce/leave-requests/', body: {
                            'leave_type': int.tryParse(typeId!) ?? typeId,
                            'start_date': start!.toIso8601String().split('T')[0],
                            'end_date':   end!.toIso8601String().split('T')[0],
                            'days_count': end!.difference(start!).inDays + 1,
                            'reason': reasonCtrl.text.trim(),
                            if (contactCtrl.text.trim().isNotEmpty) 'emergency_contact': contactCtrl.text.trim(),
                          });
                          await _loadLeaves(api);
                          if (mounted) setState(() {});
                        } catch (e) {
                          final message = e.toString().replaceFirst('Exception: ', '');
                          _snack(message.toUpperCase().contains('CODE_EXISTS')
                              ? 'This employee code already exists. Please use a unique code.'
                              : message);
                        }
                      },
                      child: const Text('Submit Request'),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        );
      }),
    );
  }

  // ── EMPLOYEES ───────────────────────────────────────────────────────────────
  Widget _employees() {
    final filtered = employees.where((e) =>
        _empSearch.isEmpty ||
        '${e['full_name'] ?? e['name'] ?? ''}'.toLowerCase().contains(_empSearch.toLowerCase()) ||
        '${e['employee_code'] ?? ''}'.toLowerCase().contains(_empSearch.toLowerCase()))
        .where((e) => _employeeTypeFilter == 'all' || '${e['employment_type'] ?? e['employee_type'] ?? ''}'.toLowerCase() == _employeeTypeFilter)
        .toList();
    final permanent = employees.where((e) => '${e['employment_type'] ?? e['employee_type'] ?? ''}'.toLowerCase() == 'permanent').length;
    final contract = employees.where((e) => '${e['employment_type'] ?? e['employee_type'] ?? ''}'.toLowerCase() == 'contract').length;
    final pending = pendingApprovals.length;
    return ListView(padding: const EdgeInsets.all(18), children: [
      Row(children: [
        const Icon(Icons.groups_2_outlined, size: 25, color: Color(0xFF475569)),
        const SizedBox(width: 9),
        const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Employee Management', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          SizedBox(height: 3),
          Text('Manage employees and approve onboarding requests', style: TextStyle(fontSize: 11, color: Color(0xFF64748B))),
        ])),
        FilledButton.icon(onPressed: () => _showAddEmployeeDialog(), icon: const Icon(Icons.add, size: 16), label: const Text('Add Employee')),
      ]),
      const SizedBox(height: 14),
      LayoutBuilder(builder: (_, size) {
        final width = size.maxWidth >= 900 ? (size.maxWidth - 36) / 4 : (size.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          _metric('Total Employees', employees.length, Icons.people_outline, Colors.blue, width),
          _metric('Permanent', permanent, Icons.business_center_outlined, Colors.indigo, width),
          _metric('Contract', contract, Icons.badge_outlined, Colors.teal, width),
          _metric('Pending Approval', pending, Icons.schedule_outlined, Colors.orange, width),
        ]);
      }),
      const SizedBox(height: 10),
      Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE2E8F0)))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          _employeeTabButton('employees', 'Employees'),
          _employeeTabButton('approvals', 'Pending Approvals ($pending)'),
        ]),
      ),
      const SizedBox(height: 12),
      if (_employeeTab == 'employees') ...[
      TextField(
        decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search…', isDense: true),
        onChanged: (v) => setState(() => _empSearch = v),
      ),
      const SizedBox(height: 10),
      _boxWrap(
        child: Padding(
        padding: const EdgeInsets.all(14),
        child: filtered.isEmpty
            ? const Padding(padding: EdgeInsets.all(24), child: Text('No employees found.', textAlign: TextAlign.center))
            : ListView.separated(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) {
                  final e = filtered[i];
                  return ListTile(
                    dense: true,
                    onTap: () => _showEmployeeDetails(e),
                    leading: CircleAvatar(child: Text(_initials(e))),
                    title: Text('${e['full_name'] ?? e['name'] ?? 'Employee'}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    subtitle: Text('${e['employee_code'] ?? ''} • ${e['department_name'] ?? e['department'] ?? 'No department'} • ${e['designation_name'] ?? e['designation'] ?? 'No designation'}', style: const TextStyle(fontSize: 10)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      _chip('${e['status'] ?? ''}'),
                      PopupMenuButton<String>(
                        iconSize: 18,
                        onSelected: (action) {
                          if (action == 'view')   _showEmployeeDetails(e);
                          if (action == 'edit')   _showAddEmployeeDialog(employee: e);
                          if (action == 'reset')  _resetEmployeePassword(e);
                          if (action == 'delete') _deleteEmployee(e);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'view',   child: Text('View')),
                          PopupMenuItem(value: 'edit',   child: Text('Edit')),
                          PopupMenuItem(value: 'reset',  child: Text('Reset Password')),
                          PopupMenuItem(value: 'delete', child: Text('Delete', style: TextStyle(color: Colors.red))),
                        ],
                      ),
                    ]),
                  );
                }),
        ),
      ),
      ] else
        _pendingApprovalsTable(),
    ]);
  }

  Widget _employeeTabButton(String value, String label) {
    final selected = _employeeTab == value;
    return InkWell(
      onTap: () => setState(() => _employeeTab = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: selected ? const Color(0xFF2563EB) : Colors.transparent, width: 2))),
        child: Text(label, style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? const Color(0xFF2563EB) : const Color(0xFF64748B))),
      ),
    );
  }

  Widget _pendingApprovalsTable() {
    if (_pendingApprovalsLoading) return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
    if (_pendingApprovalsError != null) {
      return Container(
        padding: const EdgeInsets.all(24), decoration: _box(),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.error_outline, color: Color(0xFFDC2626)),
          const SizedBox(height: 8),
          const Text('Could not load pending approvals.', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(_pendingApprovalsError!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _loadPendingApprovals(context.read<AuthProvider>().api),
            icon: const Icon(Icons.refresh, size: 16), label: const Text('Retry'),
          ),
        ]),
      );
    }
    if (pendingApprovals.isEmpty) return Container(padding: const EdgeInsets.all(28), decoration: _box(), child: const Text('No pending approval requests.', textAlign: TextAlign.center));
    return Container(
      decoration: _box(),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
          columnSpacing: 28,
          columns: const [
            DataColumn(label: Text('Username')), DataColumn(label: Text('Name')),
            DataColumn(label: Text('Department')), DataColumn(label: Text('Designation')),
            DataColumn(label: Text('Company Type')), DataColumn(label: Text('Actions')),
          ],
          rows: pendingApprovals.map((profile) => DataRow(cells: [
            DataCell(Text('${profile['username'] ?? profile['employee_id'] ?? profile['employee_code'] ?? '—'}')),
            DataCell(Text('${profile['name'] ?? profile['full_name'] ?? '—'}')),
            DataCell(Text('${profile['department_name'] ?? profile['department'] ?? 'N/A'}')),
            DataCell(Text('${profile['designation_name'] ?? profile['designation'] ?? 'employee'}')),
            DataCell(_companyTypeChip('${profile['company_type'] ?? profile['role'] ?? 'CLIENT'}')),
            DataCell(Row(mainAxisSize: MainAxisSize.min, children: [
              FilledButton.icon(onPressed: () => _reviewOnboarding(profile, approved: true), icon: const Icon(Icons.check, size: 13), label: const Text('Approve'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A), visualDensity: VisualDensity.compact)),
              const SizedBox(width: 6),
              FilledButton.icon(onPressed: () => _reviewOnboarding(profile, approved: false), icon: const Icon(Icons.close, size: 13), label: const Text('Reject'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444), visualDensity: VisualDensity.compact)),
            ])),
          ])).toList(),
        ),
      ),
    );
  }

  Widget _companyTypeChip(String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(4)),
    child: Text(value.toUpperCase(), style: const TextStyle(fontSize: 9, color: Color(0xFF2563EB), fontWeight: FontWeight.w700)),
  );

  Future<void> _reviewOnboarding(Map<String, dynamic> profile, {required bool approved}) async {
    final id = profile['id'] ?? profile['user_id'] ?? profile['profile_id'];
    if (id == null) { _snack('This approval request has no profile ID.'); return; }
    final api = context.read<AuthProvider>().api;
    try {
      await api.post(
        '/api/auth/projectadmin/approvals/$id/${approved ? 'approve' : 'reject'}/',
        body: {},
      );
      _snack(approved ? 'Employee approved successfully.' : 'Employee request rejected.');
      await Future.wait([_loadEmployees(api), _loadPendingApprovals(api)]);
      if (mounted) setState(() {});
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
  }

  String _initials(Map<String, dynamic> employee) {
    final name = '${employee['full_name'] ?? employee['name'] ?? 'Employee'}'.trim();
    return name.split(RegExp(r'\s+')).where((part) => part.isNotEmpty).take(2).map((part) => part[0].toUpperCase()).join();
  }

  void _showEmployeeDetails(Map<String, dynamic> employee) {
    final fields = <(String, String)>[
      ('Employee Code', '${employee['employee_code'] ?? '—'}'),
      ('Email', '${employee['email'] ?? '—'}'),
      ('Contact', '${employee['contact_number'] ?? employee['phone'] ?? '—'}'),
      ('Department', '${employee['department_name'] ?? employee['department'] ?? '—'}'),
      ('Designation', '${employee['designation_name'] ?? employee['designation'] ?? '—'}'),
      ('Employment Type', '${employee['employment_type'] ?? '—'}'),
      ('Wage Type', '${employee['wage_type'] ?? '—'}'),
      ('Joining Date', '${employee['joining_date'] ?? employee['date_of_joining'] ?? '—'}'),
      ('Basic Salary', '${employee['basic_structure'] ?? employee['salary'] ?? '—'}'),
      ('Address', '${employee['permanent_address'] ?? employee['address'] ?? '—'}'),
    ];
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Row(children: [
          CircleAvatar(child: Text(_initials(employee))),
          const SizedBox(width: 10),
          Expanded(child: Text('${employee['full_name'] ?? employee['name'] ?? 'Employee'}')),
        ]),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _chip('${employee['status'] ?? ''}'),
                const SizedBox(height: 12),
                ...fields.map((field) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 130, child: Text(field.$1, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                    Expanded(child: Text(field.$2, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
                  ]),
                )),
              ],
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }

  void _showAddEmployeeDialog({Map<String, dynamic>? employee}) {
    final api = context.read<AuthProvider>().api;
    String formDate(dynamic raw) {
      final value = '${raw ?? ''}';
      final date = DateTime.tryParse(value);
      return date == null
          ? value
          : '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
    }

    String option(dynamic raw, List<String> options, String fallback) {
      final value = '${raw ?? ''}'.toLowerCase();
      return options.firstWhere(
        (option) => option.toLowerCase() == value,
        orElse: () => fallback,
      );
    }

    _nameCtrl.text = '${employee?['full_name'] ?? employee?['name'] ?? ''}';
    _codeCtrl.text = '${employee?['employee_code'] ?? ''}';
    _deptCtrl.text = '${employee?['department_name'] ?? employee?['department'] ?? ''}';
    _desigCtrl.text = '${employee?['designation_name'] ?? employee?['designation'] ?? ''}';
    final emailCtrl = TextEditingController(text: '${employee?['email'] ?? ''}');
    final phoneCtrl = TextEditingController(text: '${employee?['contact_number'] ?? employee?['phone'] ?? ''}');
    final addressCtrl = TextEditingController(text: '${employee?['permanent_address'] ?? employee?['address'] ?? ''}');
    final joinCtrl = TextEditingController(text: formDate(employee?['joining_date'] ?? employee?['date_of_joining']));
    final salaryCtrl = TextEditingController(text: '${employee?['basic_structure'] ?? employee?['salary'] ?? '0'}');
    final birthCtrl = TextEditingController(text: formDate(employee?['date_of_birth'] ?? employee?['dob']));
    String gender = option(employee?['gender'], const ['Male', 'Female', 'Other'], 'Male');
    String employmentType = option(employee?['employment_type'] ?? employee?['employee_type'], const ['Permanent', 'Contract', 'Temporary'], 'Permanent');
    String wageType = option(employee?['wage_type'], const ['Monthly', 'Daily', 'Hourly'], 'Monthly');

    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          const border = Color(0xFFDDE2E8);
          const labelStyle = TextStyle(fontSize: 10, fontWeight: FontWeight.w500);
          InputDecoration inputDecoration({String? hint, Widget? suffixIcon}) => InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
            suffixIcon: suffixIcon,
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: border)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: Color(0xFF2563EB))),
          );
          Widget field(String label, Widget input) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: labelStyle), const SizedBox(height: 4), input,
          ]);
          String displayDate(DateTime date) => '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';
          Future<void> pickDate(TextEditingController controller) async {
            final picked = await showDatePicker(
              context: dialogContext,
              initialDate: DateTime.tryParse(controller.text) ?? DateTime.now(),
              firstDate: DateTime(1940), lastDate: DateTime(2100),
            );
            if (picked != null) controller.text = displayDate(picked);
          }
          String? apiDate(String value) {
            if (value.trim().isEmpty) return null;
            final parts = value.split('-');
            if (parts.length == 3 && parts[0].length == 2) return '${parts[2]}-${parts[1]}-${parts[0]}';
            return value;
          }

          return Dialog(
            insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 504),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 11, 10, 10),
                  child: Row(children: [
                    Expanded(child: Text(employee == null ? 'Add Employee' : 'Edit Employee', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
                    IconButton(visualDensity: VisualDensity.compact, iconSize: 18, color: const Color(0xFF64748B), onPressed: () => Navigator.pop(dialogContext), icon: const Icon(Icons.close)),
                  ]),
                ),
                const Divider(height: 1, color: border),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Column(children: [
                      Row(children: [
                        Expanded(child: field('Employee Code *', TextField(controller: _codeCtrl, decoration: inputDecoration()))),
                        const SizedBox(width: 12),
                        Expanded(child: field('Full Name *', TextField(controller: _nameCtrl, decoration: inputDecoration()))),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: field('Contact Number *', TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: inputDecoration()))),
                        const SizedBox(width: 12),
                        Expanded(child: field('Email *', TextField(controller: emailCtrl, keyboardType: TextInputType.emailAddress, decoration: inputDecoration()))),
                      ]),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: field('Date of Birth', TextField(controller: birthCtrl, readOnly: true, onTap: () => pickDate(birthCtrl), decoration: inputDecoration(hint: 'dd-mm-yyyy', suffixIcon: const Icon(Icons.calendar_today_outlined, size: 15))))),
                        const SizedBox(width: 12),
                        Expanded(child: field('Joining Date', TextField(controller: joinCtrl, readOnly: true, onTap: () => pickDate(joinCtrl), decoration: inputDecoration(hint: 'dd-mm-yyyy', suffixIcon: const Icon(Icons.calendar_today_outlined, size: 15))))),
                      ]),
                      const SizedBox(height: 12),
                      Align(alignment: Alignment.centerLeft, child: SizedBox(width: 230, child: field('Basic Salary (₹)', TextField(controller: salaryCtrl, keyboardType: TextInputType.number, decoration: inputDecoration())))),
                      const SizedBox(height: 12),
                      field('Permanent Address *', TextField(controller: addressCtrl, minLines: 2, maxLines: 2, decoration: inputDecoration())),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(child: field('Gender *', DropdownButtonFormField<String>(initialValue: gender, isDense: true, decoration: inputDecoration(), items: const ['Male', 'Female', 'Other'].map((value) => DropdownMenuItem(value: value, child: Text(value, style: const TextStyle(fontSize: 12)))).toList(), onChanged: (value) => setDialogState(() => gender = value!)))),
                        const SizedBox(width: 12),
                        Expanded(child: field('Employment Type *', DropdownButtonFormField<String>(initialValue: employmentType, isDense: true, decoration: inputDecoration(), items: const ['Permanent', 'Contract', 'Temporary'].map((value) => DropdownMenuItem(value: value, child: Text(value, style: const TextStyle(fontSize: 12)))).toList(), onChanged: (value) => setDialogState(() => employmentType = value!)))),
                        const SizedBox(width: 12),
                        Expanded(child: field('Wage Type *', DropdownButtonFormField<String>(initialValue: wageType, isDense: true, decoration: inputDecoration(), items: const ['Monthly', 'Daily', 'Hourly'].map((value) => DropdownMenuItem(value: value, child: Text(value, style: const TextStyle(fontSize: 12)))).toList(), onChanged: (value) => setDialogState(() => wageType = value!)))),
                      ]),
                    ]),
                  ),
                ),
                const Divider(height: 1, color: border),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                    OutlinedButton(style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact, side: const BorderSide(color: border)), onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
                    const SizedBox(width: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(visualDensity: VisualDensity.compact, backgroundColor: const Color(0xFF2563EB), foregroundColor: Colors.white),
                      onPressed: () async {
                        if (_nameCtrl.text.trim().isEmpty || _codeCtrl.text.trim().isEmpty || phoneCtrl.text.trim().isEmpty || emailCtrl.text.trim().isEmpty || addressCtrl.text.trim().isEmpty) {
                          _snack('Please complete all required fields.'); return;
                        }
                        if (phoneCtrl.text.trim().replaceAll(RegExp(r'\D'), '').length != 10) { _snack('Enter a valid 10-digit mobile number.'); return; }
                        try {
                          final body = {
                            'full_name': _nameCtrl.text.trim(), 'employee_code': _codeCtrl.text.trim(),
                            'email': emailCtrl.text.trim(), 'contact_number': phoneCtrl.text.trim(),
                            'date_of_birth': apiDate(birthCtrl.text), 'joining_date': apiDate(joinCtrl.text),
                            'basic_structure': salaryCtrl.text.trim().isEmpty ? '0' : salaryCtrl.text.trim(),
                            'permanent_address': addressCtrl.text.trim(),
                            // Gender uses single-letter API codes; the other choices
                            // use lowercase enum values.
                            'gender': const {'Male': 'M', 'Female': 'F', 'Other': 'O'}[gender],
                            'employment_type': employmentType.toLowerCase(),
                            'wage_type': wageType.toLowerCase(),
                          };
                          final response = employee == null
                              ? await api.post('/api/workforce/employees/', body: body)
                              : await api.put('/api/workforce/employees/${employee['id']}/', body: body);
                          for (final controller in [_nameCtrl, _codeCtrl, _deptCtrl, _desigCtrl]) {
                            controller.clear();
                          }
                          await _loadEmployees(api);
                          if (mounted) {
                            Navigator.pop(dialogContext);
                            setState(() {});
                            if (employee == null && response is Map) {
                              final result = Map<String, dynamic>.from(response);
                              _showEmployeeCredentials(result, emailCtrl.text.trim());
                            } else {
                              _snack(employee == null ? 'Employee added successfully.' : 'Employee updated successfully.');
                            }
                          }
                        } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
                      },
                      child: Text(employee == null ? 'Add Employee' : 'Save Changes'),
                    ),
                  ]),
                ),
              ]),
            ),
          );
        },
      ),
    ).whenComplete(() {
      emailCtrl.dispose(); phoneCtrl.dispose(); addressCtrl.dispose(); joinCtrl.dispose(); salaryCtrl.dispose(); birthCtrl.dispose();
    });
  }

  // ── CLOCK IN / OUT ──────────────────────────────────────────────────────────
  void _showEmployeeCredentials(Map<String, dynamic> response, String email) {
    final data = response['data'] is Map ? Map<String, dynamic>.from(response['data'] as Map) : response;
    final username = _responseValue(response, const ['username', 'user_name', 'login_username', 'login_id']);
    final password = _responseValue(response, const ['password', 'temporary_password', 'generated_password', 'initial_password', 'temp_password']);
    final credentialEmail = _responseValue(response, const ['email', 'login_email']) ?? email;
    final employeeCode = _responseValue(response, const ['employee_code', 'employee_id']) ??
        data['employee_code']?.toString() ??
        'employee';
    final credentialsReturned = username != null && password != null;

    if (credentialsReturned) {
      downloadEmployeeCredentials(
        employeeCode: employeeCode,
        email: credentialEmail,
        username: username,
        password: password,
      );
    }
    showDialog<void>(
      context: context, barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(children: [Icon(Icons.check_circle, color: Color(0xFF16A34A)), SizedBox(width: 8), Text('Employee Created Successfully')]),
        content: SizedBox(width: 360, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            credentialsReturned
                ? 'Save these login credentials now. The password is shown only once.'
                : 'Employee created, but the server did not return login credentials for this request.',
            style: const TextStyle(fontSize: 12, color: Color(0xFF92400E)),
          ),
          const SizedBox(height: 16),
          _credentialValue('Email', credentialEmail),
          _credentialValue('Username', username ?? 'Not returned by server'),
          _credentialValue('Password', password ?? 'Not returned by server'),
        ])),
        actions: [
          if (credentialsReturned)
            OutlinedButton.icon(
              onPressed: () => downloadEmployeeCredentials(
                employeeCode: employeeCode,
                email: credentialEmail,
                username: username,
                password: password,
              ),
              icon: const Icon(Icons.download_outlined, size: 16),
              label: const Text('Download'),
            ),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
        ],
      ),
    );
  }

  String? _responseValue(dynamic value, List<String> keys) {
    if (value is Map) {
      for (final key in keys) {
        final found = value[key];
        if (found != null && '$found'.trim().isNotEmpty) return '$found';
      }
      for (final nested in value.values) {
        final found = _responseValue(nested, keys);
        if (found != null) return found;
      }
    } else if (value is Iterable) {
      for (final nested in value) {
        final found = _responseValue(nested, keys);
        if (found != null) return found;
      }
    }
    return null;
  }

  Widget _credentialValue(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B))),
      const SizedBox(height: 4),
      Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(6)), child: Text(value, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
    ]),
  );

  Future<void> _clockIn() async {
    setState(() => clocking = true);
    final api = context.read<AuthProvider>().api;
    try {
      final pos = await _getLocation();
      final now = DateTime.now();
      final late = now.hour > 9 || (now.hour == 9 && now.minute > 30);
      final record = await api.post('/api/workforce/user-attendance/', body: {
        'date': _today(),
        'check_in_time': '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}',
        'latitude': pos?.latitude, 'longitude': pos?.longitude,
        'status': late ? 'late' : 'present',
      });
      if (mounted) setState(() => todayRecord = record is Map ? Map<String, dynamic>.from(record) : null);
      _snack('Checked in successfully');
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
    finally { if (mounted) setState(() => clocking = false); }
  }

  Future<void> _clockOut() async {
    setState(() => clocking = true);
    final api = context.read<AuthProvider>().api;
    try {
      final recordId = todayRecord?['id'];
      if (recordId == null) {
        throw const ApiException('Today\'s attendance record was not found. Refresh and try again.');
      }
      final now = DateTime.now();
      // This is the same action route used by the web attendance screen.
      final record = await api.patch('/api/workforce/user-attendance/$recordId/checkout/', body: {
        'check_out_time': '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}',
      });
      if (mounted) setState(() => todayRecord = record is Map ? Map<String, dynamic>.from(record) : null);
      _snack('Checked out successfully');
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
    finally { if (mounted) setState(() => clocking = false); }
  }

  Future<Position?> _getLocation() async {
    try {
      bool svc = await Geolocator.isLocationServiceEnabled();
      if (!svc) return null;
      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) return null;
      return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    } catch (_) { return null; }
  }

  Future<void> _downloadMonthlyReport(dynamic empId, String name) async {
    final api = context.read<AuthProvider>().api;
    final now = DateTime.now();
    final start = '${now.year}-${now.month.toString().padLeft(2,'0')}-01';
    final end   = now.toIso8601String().split('T')[0];
    try {
      final list = _parseList(await api.get('/api/workforce/user-attendance/history/?employee_id=$empId&start=$start&end=$end'));
      final doc = pw.Document();
      doc.addPage(pw.Page(build: (_) => pw.Column(children: [
        pw.Text('Attendance Report — $name', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
        pw.Text('Period: $start to $end'),
        pw.SizedBox(height: 12),
        pw.Table.fromTextArray(
          headers: ['Date', 'Check-In', 'Check-Out', 'Status', 'Hours'],
          data: list.map((r) => [
            '${r['date'] ?? ''}', '${r['check_in_time'] ?? '--'}',
            '${r['check_out_time'] ?? '--'}', '${r['status'] ?? ''}',
            '${r['work_hours'] ?? '--'}',
          ]).toList(),
        ),
      ])));
      await Printing.layoutPdf(onLayout: (_) async => doc.save());
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
  }

  // ── HELPERS ─────────────────────────────────────────────────────────────────
  BoxDecoration _box() => BoxDecoration(
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: const Color(0xFFE2E8F0)),
    boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 4, offset: Offset(0, 2))],
  );

  Widget _boxWrap({required Widget child}) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    child: DecoratedBox(decoration: _box(), child: child),
  );

  Widget _chip(String s) {
    final lower = s.toLowerCase();
    final color = lower.contains('present') || lower.contains('approved') || lower.contains('active')
        ? Colors.green
        : lower.contains('late') ? Colors.orange
        : lower.contains('absent') || lower.contains('rejected') ? Colors.red
        : lower.contains('half') ? Colors.purple
        : lower.contains('pending') ? Colors.blue
        : Colors.grey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
      child: Text(s.isEmpty ? '—' : s, style: TextStyle(fontSize: 9, color: color, fontWeight: FontWeight.w600)),
    );
  }

  Widget _pageHeader(String title, String sub, IconData icon) => Row(children: [
    IconButton(onPressed: () => setState(() => page = null), icon: const Icon(Icons.arrow_back)),
    Icon(icon),
    const SizedBox(width: 8),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      Text(sub, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
    ])),
  ]);

  Widget _infoBox(String label, dynamic value, Color color) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 9, color: Color(0xFF64748B))),
      const SizedBox(height: 4),
      Text('$value', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
    ]),
  );

  Widget _dateBtn(String label, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(8),
        color: Colors.white,
      ),
      child: Text(label, style: const TextStyle(fontSize: 12)),
    ),
  );

  String _statusLabel(String s) {
    final lower = s.toLowerCase();
    if (lower.contains('present'))    return 'Present';
    if (lower.contains('late'))       return 'Late';
    if (lower.contains('half'))       return 'Half Day';
    if (lower.contains('absent'))     return 'Absent';
    if (lower.contains('checked_out') || lower.contains('checked out')) return 'Checked Out';
    return s.isEmpty ? 'Not Marked' : s;
  }

  Color _statusColor(String s) {
    final lower = s.toLowerCase();
    if (lower.contains('present'))    return Colors.green;
    if (lower.contains('late'))       return Colors.orange;
    if (lower.contains('half'))       return Colors.purple;
    if (lower.contains('absent'))     return Colors.red;
    if (lower.contains('checked_out') || lower.contains('checked out')) return Colors.blueGrey;
    return Colors.grey;
  }

  Future<void> _resetEmployeePassword(Map<String, dynamic> employee) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Reset Password'),
        content: Text('Reset the password for ${employee['full_name'] ?? employee['name'] ?? 'this employee'}? A new temporary password will be downloaded.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final api = context.read<AuthProvider>().api;
    try {
      final response = await api.post('/api/workforce/employees/${employee['id']}/reset-password/', body: {});
      final creds = response is Map && response['credentials'] is Map
          ? Map<String, dynamic>.from(response['credentials'] as Map)
          : <String, dynamic>{};
      final newPassword = creds['password'] as String?;
      final username = creds['username'] as String?;
      final email = creds['email'] as String? ?? '${employee['email'] ?? ''}';
      final employeeCode = creds['employee_code'] as String? ?? '${employee['employee_code'] ?? employee['id'] ?? 'employee'}';
      if (newPassword != null) {
        downloadEmployeeCredentials(
          employeeCode: employeeCode,
          email: email,
          username: username ?? employeeCode,
          password: newPassword,
        );
      }
      if (mounted) {
        showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Row(children: [Icon(Icons.lock_reset, color: Color(0xFF2563EB)), SizedBox(width: 8), Text('Password Reset')]),
            content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('New temporary password:', style: TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              const SizedBox(height: 8),
              if (newPassword != null) _credentialValue('Password', newPassword)
              else const Text('Password reset successfully. Check email for new credentials.', style: TextStyle(fontSize: 12)),
            ]),
            actions: [
              if (newPassword != null)
                OutlinedButton.icon(
                  onPressed: () => downloadEmployeeCredentials(
                    employeeCode: employeeCode,
                    email: email,
                    username: username ?? employeeCode,
                    password: newPassword,
                  ),
                  icon: const Icon(Icons.download_outlined, size: 16),
                  label: const Text('Download'),
                ),
              FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
            ],
          ),
        );
      }
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
  }

  Future<void> _deleteEmployee(Map<String, dynamic> employee) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Employee'),
        content: Text('Delete ${employee['full_name'] ?? employee['name'] ?? 'this employee'}? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final api = context.read<AuthProvider>().api;
    try {
      await api.delete('/api/workforce/employees/${employee['id']}/');
      await _loadEmployees(api);
      if (mounted) setState(() {});
      _snack('Employee deleted successfully.');
    } catch (e) { _snack(e.toString().replaceFirst('Exception: ', '')); }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 3)));
  }
}

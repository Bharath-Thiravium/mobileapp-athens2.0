import 'package:flutter/material.dart';
import '../../core/network/api_client.dart';
import '../../services/mom_service.dart';

class MomAttendancePanel extends StatefulWidget {
  const MomAttendancePanel({
    required this.meetingId,
    required this.isCreator,
    required this.meetingStatus,
    this.onMeetingStarted,
    super.key,
  });

  final int meetingId;
  final bool isCreator;
  final String meetingStatus;
  final VoidCallback? onMeetingStarted;

  @override
  State<MomAttendancePanel> createState() => _MomAttendancePanelState();
}

class _MomAttendancePanelState extends State<MomAttendancePanel> {
  late MomService service;
  late ApiClient api;

  bool get isLive => widget.meetingStatus == 'live';
  bool get isCompleted => widget.meetingStatus == 'completed' || widget.meetingStatus == 'cancelled';
  bool get isScheduled => !isLive && !isCompleted;

  String empCode = '';
  bool codeLoading = false;
  bool startLoading = false;
  bool logLoading = false;

  AttendanceLog? log;
  int selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    api = ApiClient(baseUrl: 'https://www.ai-athens.cloud');
    service = MomService(api);
    if (widget.isCreator && isLive) {
      _fetchLog();
      _startAutoRefresh();
    }
  }

  void _startAutoRefresh() {
    Future.delayed(const Duration(seconds: 15), () {
      if (mounted && isLive) {
        _fetchLog();
        _startAutoRefresh();
      }
    });
  }

  Future<void> _fetchLog() async {
    if (!widget.isCreator) return;
    setState(() => logLoading = true);
    try {
      final response = await api.get('/api/v1/mom/${widget.meetingId}/attendance/log/');
      setState(() {
        log = AttendanceLog.fromJson(response);
      });
    } catch (e) {
      // Silently ignore
    } finally {
      if (mounted) setState(() => logLoading = false);
    }
  }

  Future<void> _handleStartMeeting() async {
    setState(() => startLoading = true);
    try {
      await api.post('/api/v1/mom/${widget.meetingId}/start/', body: {});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Meeting is now LIVE! Attendance is open.')),
        );
        widget.onMeetingStarted?.call();
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => startLoading = false);
    }
  }

  Future<void> _submitCode() async {
    if (empCode.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter employee code')));
      return;
    }
    setState(() => codeLoading = true);
    try {
      await api.post(
        '/api/v1/mom/${widget.meetingId}/attendance/code/',
        body: {'employee_code': empCode.trim()},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Attendance marked!')));
        setState(() => empCode = '');
        if (widget.isCreator) _fetchLog();
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => codeLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isCompleted) {
      return Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Row(children: [
          Icon(Icons.close_circle, color: Color(0xFFFF4D4F), size: 18),
          SizedBox(width: 8),
          Text('Attendance is closed — this meeting has ended.',
              style: TextStyle(fontSize: 13, color: Color(0xFF8C8C8C))),
        ]),
      );
    }

    if (isScheduled) {
      if (widget.isCreator) {
        return Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: const Color(0xFF1890FF)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Meeting Not Started Yet',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF1890FF))),
            const SizedBox(height: 8),
            const Text('Click Start Meeting to open attendance for participants.',
                style: TextStyle(fontSize: 13, color: Color(0xFF8C8C8C))),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: startLoading ? null : _handleStartMeeting,
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF52C41A)),
              icon: const Icon(Icons.play_circle_outline),
              label: Text(startLoading ? 'Starting...' : 'Start Meeting'),
            ),
          ]),
        );
      }
      return Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Row(children: [
          Icon(Icons.close_circle, color: Color(0xFFFF4D4F), size: 18),
          SizedBox(width: 8),
          Text('Waiting for host to start the meeting.',
              style: TextStyle(fontSize: 13, color: Color(0xFF8C8C8C))),
        ]),
      );
    }

    // LIVE
    if (widget.isCreator) {
      return Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xFFE2E8F0)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.check_circle, color: Color(0xFF52C41A), size: 18),
            SizedBox(width: 8),
            Text('Meeting Attendance',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            Spacer(),
            Chip(label: Text('LIVE'), backgroundColor: Color(0xFF52C41A)),
          ]),
          const SizedBox(height: 16),
          if (log != null) ...[
            Row(children: [
              Expanded(
                child: _buildStat('Invited', log!.totalInvited),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStat('Attended', log!.totalAttended),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStat('Attendance %', log!.attendancePct),
              ),
            ]),
            const SizedBox(height: 16),
          ],
          const Text('Mark by Employee Code',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            value: empCode,
            onChanged: (v) => setState(() => empCode = v),
            decoration: InputDecoration(
              hintText: 'Employee code / username',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
              prefixIcon: const Icon(Icons.person),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: codeLoading ? null : _submitCode,
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
            child: Text(codeLoading ? 'Marking...' : 'Mark Attendance'),
          ),
          const SizedBox(height: 16),
          if (log != null) ...[
            Row(children: [
              const Text('Attended (${log!.attended.length})',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.refresh, size: 16),
                onPressed: logLoading ? null : _fetchLog,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              ),
            ]),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: log!.attended.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(
                          child: Text('No attendance recorded yet',
                              style: TextStyle(color: Color(0xFF8C8C8C)))))
                  : Column(
                      children: log!.attended
                          .map((a) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                  Text(a.email, style: const TextStyle(fontSize: 11, color: Color(0xFF8C8C8C))),
                                ]),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: _getViaColor(a.markedVia).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: Text(_getViaLabel(a.markedVia),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: _getViaColor(a.markedVia),
                                      fontWeight: FontWeight.w600,
                                    )),
                              ),
                            ]),
                          ))
                          .toList(),
                    ),
            ),
            const SizedBox(height: 12),
            const Text('Absent (${log!.absent.length})',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFE2E8F0)),
                borderRadius: BorderRadius.circular(6),
              ),
              child: log!.absent.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Center(
                          child: Text('All participants have attended!',
                              style: TextStyle(color: Color(0xFF8C8C8C)))))
                  : Column(
                      children: log!.absent
                          .map((a) => Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(a.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                                  Text(a.email, style: const TextStyle(fontSize: 11, color: Color(0xFF8C8C8C))),
                                ]),
                              ),
                            ]),
                          ))
                          .toList(),
                    ),
            ),
          ],
        ]),
      );
    }

    // Participant view (live)
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.check_circle, color: Color(0xFF52C41A), size: 18),
          SizedBox(width: 8),
          Text('Mark Your Attendance',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          Spacer(),
          Chip(label: Text('LIVE'), backgroundColor: Color(0xFF52C41A)),
        ]),
        const SizedBox(height: 16),
        const Text('Enter your employee code to mark attendance',
            style: TextStyle(fontSize: 12, color: Color(0xFF8C8C8C))),
        const SizedBox(height: 8),
        TextField(
          value: empCode,
          onChanged: (v) => setState(() => empCode = v),
          decoration: InputDecoration(
            hintText: 'e.g. sethu_09',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6)),
            prefixIcon: const Icon(Icons.person),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: codeLoading ? null : _submitCode,
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2563EB)),
          child: Text(codeLoading ? 'Marking...' : 'Mark My Attendance'),
        ),
      ]),
    );
  }

  Widget _buildStat(String label, int value) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF8C8C8C))),
      const SizedBox(height: 4),
      Text('$value', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
    ]);
  }

  Color _getViaColor(String via) {
    switch (via) {
      case 'qr':
        return const Color(0xFF1890FF);
      case 'code':
        return const Color(0xFF52C41A);
      case 'host':
        return const Color(0xFF722ED1);
      default:
        return const Color(0xFF8C8C8C);
    }
  }

  String _getViaLabel(String via) {
    switch (via) {
      case 'qr':
        return 'QR Scan';
      case 'code':
        return 'Employee Code';
      case 'host':
        return 'Host';
      default:
        return via;
    }
  }
}

class AttendanceLog {
  final int meetingId;
  final String meetingTitle;
  final int totalInvited;
  final int totalAttended;
  final int attendancePct;
  final List<AttendedEntry> attended;
  final List<AbsentEntry> absent;

  AttendanceLog({
    required this.meetingId,
    required this.meetingTitle,
    required this.totalInvited,
    required this.totalAttended,
    required this.attendancePct,
    required this.attended,
    required this.absent,
  });

  factory AttendanceLog.fromJson(dynamic json) {
    final data = json is Map ? json : {};
    return AttendanceLog(
      meetingId: (data['meeting_id'] as num?)?.toInt() ?? 0,
      meetingTitle: data['meeting_title'] ?? '',
      totalInvited: (data['total_invited'] as num?)?.toInt() ?? 0,
      totalAttended: (data['total_attended'] as num?)?.toInt() ?? 0,
      attendancePct: (data['attendance_pct'] as num?)?.toInt() ?? 0,
      attended: (data['attended'] as List?)?.map((a) => AttendedEntry.fromJson(a)).toList() ?? [],
      absent: (data['absent'] as List?)?.map((a) => AbsentEntry.fromJson(a)).toList() ?? [],
    );
  }
}

class AttendedEntry {
  final int userId;
  final String name;
  final String email;
  final String markedVia;
  final String attendanceTime;

  AttendedEntry({
    required this.userId,
    required this.name,
    required this.email,
    required this.markedVia,
    required this.attendanceTime,
  });

  factory AttendedEntry.fromJson(Map<String, dynamic> json) => AttendedEntry(
    userId: (json['user_id'] as num).toInt(),
    name: json['name'] ?? '',
    email: json['email'] ?? '',
    markedVia: json['marked_via'] ?? 'host',
    attendanceTime: json['attendance_time'] ?? '',
  );
}

class AbsentEntry {
  final int userId;
  final String name;
  final String email;

  AbsentEntry({
    required this.userId,
    required this.name,
    required this.email,
  });

  factory AbsentEntry.fromJson(Map<String, dynamic> json) => AbsentEntry(
    userId: (json['user_id'] as num).toInt(),
    name: json['name'] ?? '',
    email: json['email'] ?? '',
  );
}

import 'package:flutter/material.dart';

class MomWorkflowSummary extends StatelessWidget {
  const MomWorkflowSummary({
    required this.participants,
    required this.meetingStatus,
    required this.meetingDateTime,
    required this.title,
    super.key,
  });

  final List<ParticipantSummary> participants;
  final String meetingStatus;
  final DateTime meetingDateTime;
  final String title;

  Map<String, int> _calculateStats() {
    final acceptedCount = participants.where((p) => p.status == 'accepted').length;
    final noResponseCount = participants.where((p) => p.status != 'accepted').length;
    final totalParticipants = participants.length;
    final acceptanceRate = totalParticipants > 0 ? ((acceptedCount / totalParticipants) * 100).round() : 0;

    return {
      'accepted': acceptedCount,
      'noResponse': noResponseCount,
      'total': totalParticipants,
      'acceptanceRate': acceptanceRate,
    };
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'scheduled':
        return const Color(0xFF1890FF);
      case 'live':
        return const Color(0xFF52C41A);
      case 'completed':
        return const Color(0xFF8C8C8C);
      case 'cancelled':
        return const Color(0xFFFF4D4F);
      default:
        return const Color(0xFF8C8C8C);
    }
  }

  Color _getAcceptanceRateColor(int rate) {
    if (rate >= 70) return const Color(0xFF3F8600);
    if (rate >= 50) return const Color(0xFFFAAD14);
    return const Color(0xFFCF1322);
  }

  @override
  Widget build(BuildContext context) {
    final stats = _calculateStats();
    final acceptedCount = stats['accepted']!;
    final noResponseCount = stats['noResponse']!;
    final totalParticipants = stats['total']!;
    final acceptanceRate = stats['acceptanceRate']!;
    final statusColor = _getStatusColor(meetingStatus);
    final rateColor = _getAcceptanceRateColor(acceptanceRate);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(7),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header with title and status tag
        Row(children: [
          const Expanded(
            child: Text('Meeting Workflow Summary',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.1),
              border: Border.all(color: statusColor.withValues(alpha: 0.4)),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(meetingStatus.toUpperCase(),
                style: TextStyle(fontSize: 11, color: statusColor, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 16),

        // Meeting Information
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Meeting Information', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 4),
          Text(_formatDateTime(meetingDateTime),
              style: const TextStyle(fontSize: 12, color: Color(0xFF8C8C8C))),
        ]),
        const SizedBox(height: 16),

        // Response Statistics
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Response Statistics', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Acceptance Rate: ', style: TextStyle(fontSize: 12)),
            Text('$acceptanceRate%',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: rateColor)),
          ]),
        ]),
        const SizedBox(height: 16),

        // Participant Status Breakdown
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Participant Status Breakdown', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: _buildStatCard(
                icon: Icons.check_circle,
                iconColor: const Color(0xFF52C41A),
                backgroundColor: const Color(0xFFF6FFED),
                count: acceptedCount,
                label: 'Accepted',
                textColor: const Color(0xFF52C41A),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                icon: Icons.schedule,
                iconColor: const Color(0xFFFAAD14),
                backgroundColor: const Color(0xFFFFFBF0),
                count: noResponseCount,
                label: 'No Response',
                textColor: const Color(0xFFFAAD14),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildStatCard(
                icon: Icons.group,
                iconColor: const Color(0xFF1890FF),
                backgroundColor: const Color(0xFFF0F5FF),
                count: totalParticipants,
                label: 'Total Invited',
                textColor: const Color(0xFF1890FF),
              ),
            ),
          ]),
        ]),
        const SizedBox(height: 16),

        // Progress Bar
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Response Progress', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: acceptanceRate / 100,
              minHeight: 8,
              backgroundColor: const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(
                acceptanceRate >= 70
                    ? const Color(0xFF52C41A)
                    : acceptanceRate >= 50
                        ? const Color(0xFFFAAD14)
                        : const Color(0xFFFF4D4F),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('$acceptanceRate% accepted',
              style: const TextStyle(fontSize: 12, color: Color(0xFF666666))),
          const SizedBox(height: 4),
          Text('$acceptedCount accepted • $noResponseCount no response',
              style: const TextStyle(fontSize: 11, color: Color(0xFF999999))),
        ]),
        const SizedBox(height: 16),

        // Workflow Status Tags
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Workflow Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _buildStatusTag('Invitations Sent: $totalParticipants', const Color(0xFF1890FF)),
            _buildStatusTag(
              'Acceptance Rate: $acceptanceRate%',
              acceptanceRate >= 70 ? const Color(0xFF52C41A) : const Color(0xFFFAAD14),
            ),
            if (meetingStatus == 'live')
              _buildStatusTag('Meeting In Progress', const Color(0xFF52C41A)),
            if (meetingStatus == 'completed')
              _buildStatusTag('Meeting Completed', const Color(0xFF8C8C8C)),
          ]),
        ]),
      ]),
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required Color iconColor,
    required Color backgroundColor,
    required int count,
    required String label,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(children: [
        Icon(icon, size: 24, color: iconColor),
        const SizedBox(height: 8),
        Text('$count', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textColor)),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Color(0xFF8C8C8C))),
      ]),
    );
  }

  Widget _buildStatusTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        border: Border.all(color: color.withValues(alpha: 0.4)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w500)),
    );
  }

  String _formatDateTime(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

class ParticipantSummary {
  const ParticipantSummary({
    required this.id,
    required this.name,
    required this.email,
    required this.status,
    required this.attended,
  });

  final int id;
  final String name;
  final String email;
  final String status;
  final bool attended;
}

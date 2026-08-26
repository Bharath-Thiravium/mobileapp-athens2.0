import '../core/network/api_client.dart';

class IncidentDashboardData {
  const IncidentDashboardData({
    required this.total,
    required this.open,
    required this.closed,
    required this.overdue,
    required this.severity,
    required this.statuses,
    required this.monthly,
  });

  final int total;
  final int open;
  final int closed;
  final int overdue;
  final Map<String, int> severity;
  final Map<String, int> statuses;
  final Map<String, int> monthly;

  double get closureRate => total == 0 ? 0 : closed * 100 / total;
  double get overdueRate => total == 0 ? 0 : overdue * 100 / total;

  factory IncidentDashboardData.fromJson(Map<String, dynamic> json) {
    Map<String, int> distribution(String key, String label) {
      final rows = json[key] is List ? json[key] as List : const [];
      return {
        for (final row in rows.whereType<Map>())
          '${row[label] ?? 'Unknown'}': int.tryParse('${row['count']}') ?? 0
      };
    }

    return IncidentDashboardData(
      total: int.tryParse('${json['total_incidents'] ?? 0}') ?? 0,
      open: int.tryParse('${json['open_incidents'] ?? 0}') ?? 0,
      closed: int.tryParse('${json['closed_incidents'] ?? 0}') ?? 0,
      overdue: int.tryParse('${json['overdue_incidents'] ?? 0}') ?? 0,
      severity: distribution('severity_distribution', 'severity_level'),
      statuses: distribution('status_distribution', 'status'),
      monthly: distribution('monthly_trends', 'month'),
    );
  }
}

class IncidentService {
  const IncidentService(this.api);
  final ApiClient api;

  Future<IncidentDashboardData> dashboard() async =>
      IncidentDashboardData.fromJson(Map<String, dynamic>.from(await api.get(
          '/api/incidentmanagement/incidents/dashboard_stats/')));

  Future<List<Map<String, dynamic>>> incidents() async {
    final data = await api.get('/api/incidentmanagement/incidents/',
        query: {'page': '1', 'page_size': '100'});
    final rows = data is List
        ? data
        : data is Map && data['results'] is List
            ? data['results'] as List
            : const [];
    return rows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<void> create(Map<String, dynamic> payload) async => api.post(
      '/api/incidentmanagement/incidents/',
      body: payload);
}

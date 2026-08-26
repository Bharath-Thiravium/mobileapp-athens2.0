class Mom {
  const Mom({
    required this.id,
    required this.title,
    required this.meetingDatetime,
    required this.location,
    required this.department,
    required this.status,
    required this.agenda,
    required this.pointsToDiscuss,
    required this.durationMinutes,
    required this.completedAt,
    required this.scheduledBy,
    required this.participants,
    required this.createdAt,
    this.canEdit = false,
    this.canDelete = false,
    this.participantsCount = 0,
  });

  final int id;
  final String title;
  final DateTime? meetingDatetime;
  final String location;
  final String department;
  final String status; // scheduled, live, completed, cancelled
  final String agenda;
  final String pointsToDiscuss;
  final int? durationMinutes;
  final DateTime? completedAt;
  final User scheduledBy;
  final List<ParticipantResponse> participants;
  final DateTime createdAt;
  final bool canEdit;
  final bool canDelete;
  final int participantsCount;

  Mom copyWith({
    int? id,
    String? title,
    DateTime? meetingDatetime,
    String? location,
    String? department,
    String? status,
    String? agenda,
    String? pointsToDiscuss,
    int? durationMinutes,
    DateTime? completedAt,
    User? scheduledBy,
    List<ParticipantResponse>? participants,
    DateTime? createdAt,
    bool? canEdit,
    bool? canDelete,
    int? participantsCount,
  }) =>
      Mom(
        id: id ?? this.id,
        title: title ?? this.title,
        meetingDatetime: meetingDatetime ?? this.meetingDatetime,
        location: location ?? this.location,
        department: department ?? this.department,
        status: status ?? this.status,
        agenda: agenda ?? this.agenda,
        pointsToDiscuss: pointsToDiscuss ?? this.pointsToDiscuss,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        completedAt: completedAt ?? this.completedAt,
        scheduledBy: scheduledBy ?? this.scheduledBy,
        participants: participants ?? this.participants,
        createdAt: createdAt ?? this.createdAt,
        canEdit: canEdit ?? this.canEdit,
        canDelete: canDelete ?? this.canDelete,
        participantsCount: participantsCount ?? this.participantsCount,
      );

  factory Mom.fromJson(Map<String, dynamic> json) => Mom(
    id: (json['id'] as num).toInt(),
    title: '${json['title'] ?? ''}',
    meetingDatetime: json['meeting_datetime'] != null
        ? DateTime.parse(json['meeting_datetime'])
        : null,
    location: '${json['location'] ?? ''}',
    department: '${json['department'] ?? ''}',
    status: '${json['status'] ?? 'scheduled'}',
    agenda: '${json['agenda'] ?? ''}',
    pointsToDiscuss: '${json['points_to_discuss'] ?? ''}',
    durationMinutes: (json['duration_minutes'] as num?)?.toInt(),
    completedAt: json['completed_at'] != null
        ? DateTime.parse(json['completed_at'])
        : null,
    scheduledBy: User.fromJson(json['scheduled_by'] ?? {}),
    participants: (json['participants'] as List?)
        ?.map((p) => ParticipantResponse.fromJson(p))
        .toList() ?? const [],
    createdAt: json['created_at'] != null
        ? DateTime.parse(json['created_at'])
        : DateTime.now(),
    canEdit: json['can_edit'] ?? false,
    canDelete: json['can_delete'] ?? false,
    participantsCount: (json['participants_count'] as num?)?.toInt() ?? 0,
  );
}

class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.username,
  });

  final int id;
  final String name;
  final String email;
  final String username;

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: (json['id'] as num?)?.toInt() ?? 0,
    name: '${json['name'] ?? json['username'] ?? ''}',
    email: '${json['email'] ?? ''}',
    username: '${json['username'] ?? ''}',
  );
}

class ParticipantResponse {
  const ParticipantResponse({
    required this.id,
    required this.momId,
    required this.userId,
    required this.status, // pending, accepted, rejected, noresponse
    required this.user,
  });

  final int id;
  final int momId;
  final int userId;
  final String status;
  final User? user;

  factory ParticipantResponse.fromJson(Map<String, dynamic> json) => ParticipantResponse(
    id: (json['id'] as num?)?.toInt() ?? 0,
    momId: (json['mom_id'] as num?)?.toInt() ?? (json['mom'] as num?)?.toInt() ?? 0,
    userId: (json['user_id'] as num?)?.toInt() ??
        (json['user'] as num?)?.toInt() ??
        (json['id'] as num?)?.toInt() ??
        0,
    status: '${json['status'] ?? 'pending'}',
    user: json['user'] != null && json['user'] is Map
        ? User.fromJson(json['user'])
        : (json['name'] != null || json['full_name'] != null || json['username'] != null)
            ? User.fromJson({
                'id': json['user_id'] ?? json['id'],
                'name': json['full_name'] ?? json['name'],
                'email': json['email'],
                'username': json['username'],
              })
            : null,
  );
}

class Participant {
  const Participant({
    required this.id,
    required this.userId,
    required this.momId,
    required this.status,
    required this.user,
  });

  final int id;
  final int userId;
  final int momId;
  final String status;
  final User? user;

  factory Participant.fromJson(Map<String, dynamic> json) => Participant(
    id: (json['id'] as num?)?.toInt() ?? 0,
    userId: (json['user_id'] as num?)?.toInt() ?? (json['user'] as num?)?.toInt() ?? 0,
    momId: (json['mom_id'] as num?)?.toInt() ?? 0,
    status: '${json['status'] ?? 'pending'}',
    user: json['user'] != null && json['user'] is Map
        ? User.fromJson(json['user'])
        : null,
  );
}

class MeetingQRToken {
  const MeetingQRToken({
    required this.token,
    required this.expiresAt,
    required this.qrImage,
  });

  final String token;
  final DateTime expiresAt;
  final String qrImage; // base64 PNG

  factory MeetingQRToken.fromJson(Map<String, dynamic> json) => MeetingQRToken(
    token: '${json['token'] ?? ''}',
    expiresAt: DateTime.parse(json['expires_at']),
    qrImage: '${json['qr_image'] ?? ''}',
  );
}

class AttendanceLog {
  const AttendanceLog({
    required this.userId,
    required this.name,
    required this.email,
    required this.markedVia, // qr, code, manual
    required this.attendanceTime,
    required this.latitude,
    required this.longitude,
  });

  final int userId;
  final String name;
  final String email;
  final String markedVia;
  final DateTime attendanceTime;
  final double? latitude;
  final double? longitude;

  factory AttendanceLog.fromJson(Map<String, dynamic> json) => AttendanceLog(
    userId: (json['user_id'] as num).toInt(),
    name: '${json['name'] ?? ''}',
    email: '${json['email'] ?? ''}',
    markedVia: '${json['marked_via'] ?? 'manual'}',
    attendanceTime: DateTime.parse(json['attendance_time']),
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
  );
}

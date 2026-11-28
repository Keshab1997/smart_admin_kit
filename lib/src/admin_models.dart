/// Core data model for the admin kit: roles, managed users, remote control
/// state (feature flags + maintenance + announcement) and audit entries.
library;

enum AdminRole {
  user,
  moderator,
  admin,
  owner,
}

extension AdminRoleX on AdminRole {
  int get rank => index;

  /// Moderator and above.
  bool get canModerate => rank >= AdminRole.moderator.rank;

  /// Admin and above.
  bool get canAdministrate => rank >= AdminRole.admin.rank;

  static AdminRole parse(String? raw) {
    for (final role in AdminRole.values) {
      if (role.name == raw) return role;
    }
    return AdminRole.user;
  }
}

class AdminUserRecord {
  final String id;
  final String displayName;
  final String email;
  final AdminRole role;
  final bool banned;
  final DateTime? lastActiveAt;

  const AdminUserRecord({
    required this.id,
    required this.displayName,
    this.email = '',
    this.role = AdminRole.user,
    this.banned = false,
    this.lastActiveAt,
  });

  AdminUserRecord copyWith({
    String? displayName,
    String? email,
    AdminRole? role,
    bool? banned,
    DateTime? lastActiveAt,
  }) =>
      AdminUserRecord(
        id: id,
        displayName: displayName ?? this.displayName,
        email: email ?? this.email,
        role: role ?? this.role,
        banned: banned ?? this.banned,
        lastActiveAt: lastActiveAt ?? this.lastActiveAt,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': displayName,
        'email': email,
        'role': role.name,
        'banned': banned,
        if (lastActiveAt != null)
          'lastActiveAt': lastActiveAt!.toUtc().toIso8601String(),
      };

  factory AdminUserRecord.fromJson(Map<String, dynamic> json) =>
      AdminUserRecord(
        id: json['id'] as String? ?? '',
        displayName: json['name'] as String? ?? '',
        email: json['email'] as String? ?? '',
        role: AdminRoleX.parse(json['role'] as String?),
        banned: json['banned'] as bool? ?? false,
        lastActiveAt: DateTime.tryParse(json['lastActiveAt'] as String? ?? ''),
      );
}

enum AnnouncementSeverity {
  info,
  warning,
  critical,
}

class AdminAnnouncement {
  final String id;
  final String message;
  final String messageBn;
  final AnnouncementSeverity severity;
  final bool active;

  const AdminAnnouncement({
    required this.id,
    required this.message,
    this.messageBn = '',
    this.severity = AnnouncementSeverity.info,
    this.active = true,
  });

  String textFor({required bool bangla}) =>
      bangla && messageBn.trim().isNotEmpty ? messageBn : message;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'message': message,
        'messageBn': messageBn,
        'severity': severity.name,
        'active': active,
      };

  factory AdminAnnouncement.fromJson(Map<String, dynamic> json) =>
      AdminAnnouncement(
        id: json['id'] as String? ?? '',
        message: json['message'] as String? ?? '',
        messageBn: json['messageBn'] as String? ?? '',
        severity: AnnouncementSeverity.values.firstWhere(
          (s) => s.name == json['severity'],
          orElse: () => AnnouncementSeverity.info,
        ),
        active: json['active'] as bool? ?? false,
      );
}

class MaintenanceState {
  final bool enabled;
  final String message;
  final String messageBn;

  const MaintenanceState({
    this.enabled = false,
    this.message = '',
    this.messageBn = '',
  });

  String textFor({required bool bangla}) =>
      bangla && messageBn.trim().isNotEmpty ? messageBn : message;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'enabled': enabled,
        'message': message,
        'messageBn': messageBn,
      };

  factory MaintenanceState.fromJson(Map<String, dynamic> json) =>
      MaintenanceState(
        enabled: json['enabled'] as bool? ?? false,
        message: json['message'] as String? ?? '',
        messageBn: json['messageBn'] as String? ?? '',
      );
}

/// Everything an app needs to be remotely steered by its admin:
/// boolean feature flags, maintenance mode and an optional announcement.
class RemoteControlState {
  final Map<String, bool> flags;
  final MaintenanceState maintenance;
  final AdminAnnouncement? announcement;

  const RemoteControlState({
    this.flags = const <String, bool>{},
    this.maintenance = const MaintenanceState(),
    this.announcement,
  });

  RemoteControlState copyWith({
    Map<String, bool>? flags,
    MaintenanceState? maintenance,
    AdminAnnouncement? announcement,
    bool clearAnnouncement = false,
  }) =>
      RemoteControlState(
        flags: flags ?? this.flags,
        maintenance: maintenance ?? this.maintenance,
        announcement:
            clearAnnouncement ? null : (announcement ?? this.announcement),
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'flags': flags,
        'maintenance': maintenance.toJson(),
        if (announcement != null) 'announcement': announcement!.toJson(),
      };

  factory RemoteControlState.fromJson(Map<String, dynamic> json) {
    final rawFlags = json['flags'];
    final flags = <String, bool>{};
    if (rawFlags is Map) {
      rawFlags.forEach((key, value) {
        if (value is bool) flags['$key'] = value;
      });
    }
    final rawMaintenance = json['maintenance'];
    final rawAnnouncement = json['announcement'];
    return RemoteControlState(
      flags: flags,
      maintenance: rawMaintenance is Map<String, dynamic>
          ? MaintenanceState.fromJson(rawMaintenance)
          : const MaintenanceState(),
      announcement: rawAnnouncement is Map<String, dynamic>
          ? AdminAnnouncement.fromJson(rawAnnouncement)
          : null,
    );
  }
}

class AdminAuditEntry {
  final String id;
  final String actorId;
  final String action;
  final String targetId;
  final String detail;
  final DateTime atUtc;

  const AdminAuditEntry({
    required this.id,
    required this.actorId,
    required this.action,
    this.targetId = '',
    this.detail = '',
    required this.atUtc,
  });

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'actorId': actorId,
        'action': action,
        'targetId': targetId,
        'detail': detail,
        'at': atUtc.toUtc().toIso8601String(),
      };

  factory AdminAuditEntry.fromJson(Map<String, dynamic> json) =>
      AdminAuditEntry(
        id: json['id'] as String? ?? '',
        actorId: json['actorId'] as String? ?? '',
        action: json['action'] as String? ?? '',
        targetId: json['targetId'] as String? ?? '',
        detail: json['detail'] as String? ?? '',
        atUtc: DateTime.tryParse(json['at'] as String? ?? '')?.toUtc() ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
}

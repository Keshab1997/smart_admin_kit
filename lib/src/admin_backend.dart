import 'admin_models.dart';

/// Port to whatever backend the host app uses (Firebase, Supabase, REST…).
/// Implement it directly, wire closures via [CallbackAdminAdapter], or use
/// [InMemoryAdminAdapter] in tests and demos.
abstract class AdminBackendAdapter {
  Future<AdminRole> fetchRoleFor(String userId);

  Future<List<AdminUserRecord>> fetchUsers({String query = '', int limit = 50});

  Future<void> updateUser(AdminUserRecord updated);

  Future<RemoteControlState> fetchRemoteControl();

  Future<void> saveRemoteControl(RemoteControlState state);

  Future<void> appendAudit(AdminAuditEntry entry);

  Future<List<AdminAuditEntry>> fetchAudit({int limit = 50});
}

/// Adapter built from closures — wire only what the app actually uses.
/// Unwired read operations return safe empty values; unwired write
/// operations throw [UnsupportedError] so mistakes surface in development.
class CallbackAdminAdapter implements AdminBackendAdapter {
  final Future<AdminRole> Function(String userId)? onFetchRole;
  final Future<List<AdminUserRecord>> Function(String query, int limit)?
      onFetchUsers;
  final Future<void> Function(AdminUserRecord updated)? onUpdateUser;
  final Future<RemoteControlState> Function()? onFetchRemoteControl;
  final Future<void> Function(RemoteControlState state)? onSaveRemoteControl;
  final Future<void> Function(AdminAuditEntry entry)? onAppendAudit;
  final Future<List<AdminAuditEntry>> Function(int limit)? onFetchAudit;

  const CallbackAdminAdapter({
    this.onFetchRole,
    this.onFetchUsers,
    this.onUpdateUser,
    this.onFetchRemoteControl,
    this.onSaveRemoteControl,
    this.onAppendAudit,
    this.onFetchAudit,
  });

  @override
  Future<AdminRole> fetchRoleFor(String userId) =>
      onFetchRole?.call(userId) ?? Future.value(AdminRole.user);

  @override
  Future<List<AdminUserRecord>> fetchUsers({
    String query = '',
    int limit = 50,
  }) =>
      onFetchUsers?.call(query, limit) ??
      Future.value(const <AdminUserRecord>[]);

  @override
  Future<void> updateUser(AdminUserRecord updated) {
    final handler = onUpdateUser;
    if (handler == null) {
      throw UnsupportedError('CallbackAdminAdapter.onUpdateUser is not wired');
    }
    return handler(updated);
  }

  @override
  Future<RemoteControlState> fetchRemoteControl() =>
      onFetchRemoteControl?.call() ??
      Future.value(const RemoteControlState());

  @override
  Future<void> saveRemoteControl(RemoteControlState state) {
    final handler = onSaveRemoteControl;
    if (handler == null) {
      throw UnsupportedError(
        'CallbackAdminAdapter.onSaveRemoteControl is not wired',
      );
    }
    return handler(state);
  }

  @override
  Future<void> appendAudit(AdminAuditEntry entry) =>
      onAppendAudit?.call(entry) ?? Future.value();

  @override
  Future<List<AdminAuditEntry>> fetchAudit({int limit = 50}) =>
      onFetchAudit?.call(limit) ?? Future.value(const <AdminAuditEntry>[]);
}

/// Fully working in-memory backend for widget tests, demos and previews.
class InMemoryAdminAdapter implements AdminBackendAdapter {
  final List<AdminUserRecord> _users;
  final List<AdminAuditEntry> auditEntries = <AdminAuditEntry>[];
  RemoteControlState remoteState;

  InMemoryAdminAdapter({
    List<AdminUserRecord> seedUsers = const <AdminUserRecord>[],
    this.remoteState = const RemoteControlState(),
  }) : _users = List<AdminUserRecord>.from(seedUsers);

  List<AdminUserRecord> get users => List.unmodifiable(_users);

  @override
  Future<AdminRole> fetchRoleFor(String userId) async {
    for (final u in _users) {
      if (u.id == userId) return u.role;
    }
    return AdminRole.user;
  }

  @override
  Future<List<AdminUserRecord>> fetchUsers({
    String query = '',
    int limit = 50,
  }) async {
    final q = query.trim().toLowerCase();
    final matched = q.isEmpty
        ? _users
        : _users
            .where((u) =>
                u.id.toLowerCase().contains(q) ||
                u.displayName.toLowerCase().contains(q) ||
                u.email.toLowerCase().contains(q))
            .toList();
    return matched.take(limit < 1 ? 1 : limit).toList(growable: false);
  }

  @override
  Future<void> updateUser(AdminUserRecord updated) async {
    final idx = _users.indexWhere((u) => u.id == updated.id);
    if (idx < 0) {
      _users.add(updated);
    } else {
      _users[idx] = updated;
    }
  }

  @override
  Future<RemoteControlState> fetchRemoteControl() async => remoteState;

  @override
  Future<void> saveRemoteControl(RemoteControlState state) async {
    remoteState = state;
  }

  @override
  Future<void> appendAudit(AdminAuditEntry entry) async {
    auditEntries.insert(0, entry);
  }

  @override
  Future<List<AdminAuditEntry>> fetchAudit({int limit = 50}) async =>
      auditEntries.take(limit < 1 ? 1 : limit).toList(growable: false);
}

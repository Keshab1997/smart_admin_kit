import 'package:flutter/foundation.dart';

import 'admin_backend.dart';
import 'admin_models.dart';

/// Admin-side user management: searchable list, ban/unban, role changes —
/// every mutation goes through the adapter and lands in the audit log with
/// the acting admin's id.
class AdminUserManager extends ChangeNotifier {
  final AdminBackendAdapter adapter;

  /// Id of the admin performing actions; recorded on every audit entry.
  final String actorId;
  final DateTime Function() _now;

  List<AdminUserRecord> _users = const <AdminUserRecord>[];
  List<AdminAuditEntry> _audit = const <AdminAuditEntry>[];
  String _query = '';
  bool _isBusy = false;
  String? _lastError;

  AdminUserManager({
    required this.adapter,
    required this.actorId,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  List<AdminUserRecord> get users => List.unmodifiable(_users);
  List<AdminAuditEntry> get audit => List.unmodifiable(_audit);
  String get query => _query;
  bool get isBusy => _isBusy;
  String? get lastError => _lastError;

  Future<void> loadUsers({String query = '', int limit = 50}) async {
    _query = query;
    _isBusy = true;
    _lastError = null;
    notifyListeners();
    try {
      _users = await adapter.fetchUsers(query: query, limit: limit);
    } catch (err) {
      _lastError = err.toString();
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<bool> setBanned(
    String userId,
    bool banned, {
    String reason = '',
  }) =>
      _mutate(
        userId,
        (u) => u.copyWith(banned: banned),
        action: banned ? 'user.ban' : 'user.unban',
        detail: reason,
      );

  Future<bool> setRole(String userId, AdminRole role) => _mutate(
        userId,
        (u) => u.copyWith(role: role),
        action: 'user.role',
        detail: role.name,
      );

  Future<void> loadAudit({int limit = 50}) async {
    try {
      _audit = await adapter.fetchAudit(limit: limit);
      _lastError = null;
    } catch (err) {
      _lastError = err.toString();
    }
    notifyListeners();
  }

  Future<bool> _mutate(
    String userId,
    AdminUserRecord Function(AdminUserRecord current) change, {
    required String action,
    String detail = '',
  }) async {
    final idx = _users.indexWhere((u) => u.id == userId);
    if (idx < 0) {
      _lastError = 'user_not_loaded:$userId';
      notifyListeners();
      return false;
    }
    final updated = change(_users[idx]);
    _isBusy = true;
    _lastError = null;
    notifyListeners();
    try {
      await adapter.updateUser(updated);
      final at = _now().toUtc();
      await adapter.appendAudit(AdminAuditEntry(
        id: 'audit-${at.microsecondsSinceEpoch}',
        actorId: actorId,
        action: action,
        targetId: userId,
        detail: detail,
        atUtc: at,
      ));
      _users = List<AdminUserRecord>.of(_users)..[idx] = updated;
      return true;
    } catch (err) {
      _lastError = err.toString();
      return false;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }
}

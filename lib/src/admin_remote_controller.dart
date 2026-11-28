import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'admin_backend.dart';
import 'admin_models.dart';

/// Offline-first remote control for the whole app: boolean feature flags,
/// maintenance mode and an announcement banner.
///
/// Reader side (every user): [refresh] pulls the latest state and caches it
/// in `shared_preferences`, so the last known flags keep working offline.
/// Writer side (admins): [setFlag], [setMaintenance], [publishAnnouncement]
/// push through the adapter and optionally record an audit entry.
class AdminRemoteController extends ChangeNotifier {
  static const String _kCacheKey = 'admin_remote.state_cache';

  final AdminBackendAdapter adapter;
  final SharedPreferences _prefs;
  final Map<String, bool> defaultFlags;
  final DateTime Function() _now;

  RemoteControlState _state;
  bool _isRefreshing = false;
  DateTime? _lastRefreshedAt;
  String? _lastError;

  AdminRemoteController._({
    required this.adapter,
    required SharedPreferences prefs,
    required this.defaultFlags,
    required DateTime Function() now,
  })  : _prefs = prefs,
        _state = RemoteControlState(flags: Map<String, bool>.of(defaultFlags)),
        _now = now {
    final raw = _prefs.getString(_kCacheKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        _state = _withDefaults(RemoteControlState.fromJson(decoded));
      } catch (_) {
        // Corrupted cache falls back to defaults.
      }
    }
  }

  static Future<AdminRemoteController> create({
    required AdminBackendAdapter adapter,
    SharedPreferences? prefs,
    Map<String, bool> defaultFlags = const <String, bool>{},
    DateTime Function()? now,
  }) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    return AdminRemoteController._(
      adapter: adapter,
      prefs: p,
      defaultFlags: Map<String, bool>.of(defaultFlags),
      now: now ?? DateTime.now,
    );
  }

  RemoteControlState get state => _state;
  bool get isRefreshing => _isRefreshing;
  DateTime? get lastRefreshedAt => _lastRefreshedAt;
  String? get lastError => _lastError;

  MaintenanceState get maintenance => _state.maintenance;

  AdminAnnouncement? get activeAnnouncement {
    final a = _state.announcement;
    return (a != null && a.active && a.message.trim().isNotEmpty) ? a : null;
  }

  bool isEnabled(String flag, {bool fallback = false}) =>
      _state.flags[flag] ?? defaultFlags[flag] ?? fallback;

  /// Pulls the latest remote state. Returns `false` (and keeps the cached
  /// state) when the backend is unreachable.
  Future<bool> refresh() async {
    _isRefreshing = true;
    _lastError = null;
    notifyListeners();
    try {
      final fetched = await adapter.fetchRemoteControl();
      _state = _withDefaults(fetched);
      _lastRefreshedAt = _now().toUtc();
      await _persistCache();
      return true;
    } catch (err) {
      _lastError = err.toString();
      return false;
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  // ---- Admin (writer) side ------------------------------------------------

  Future<void> setFlag(String name, bool value, {String? actorId}) =>
      _push(
        _state.copyWith(flags: {..._state.flags, name: value}),
        actorId: actorId,
        action: 'flag.set',
        detail: '$name=$value',
      );

  Future<void> setMaintenance({
    required bool enabled,
    String message = '',
    String messageBn = '',
    String? actorId,
  }) =>
      _push(
        _state.copyWith(
          maintenance: MaintenanceState(
            enabled: enabled,
            message: message,
            messageBn: messageBn,
          ),
        ),
        actorId: actorId,
        action: 'maintenance.${enabled ? 'on' : 'off'}',
        detail: message,
      );

  Future<void> publishAnnouncement(
    AdminAnnouncement announcement, {
    String? actorId,
  }) =>
      _push(
        _state.copyWith(announcement: announcement),
        actorId: actorId,
        action: 'announcement.publish',
        detail: announcement.message,
      );

  Future<void> clearAnnouncement({String? actorId}) => _push(
        _state.copyWith(clearAnnouncement: true),
        actorId: actorId,
        action: 'announcement.clear',
      );

  Future<void> _push(
    RemoteControlState next, {
    required String action,
    String detail = '',
    String? actorId,
  }) async {
    await adapter.saveRemoteControl(next);
    _state = next;
    await _persistCache();
    if (actorId != null && actorId.isNotEmpty) {
      final at = _now().toUtc();
      await adapter.appendAudit(AdminAuditEntry(
        id: 'audit-${at.microsecondsSinceEpoch}',
        actorId: actorId,
        action: action,
        detail: detail,
        atUtc: at,
      ));
    }
    notifyListeners();
  }

  RemoteControlState _withDefaults(RemoteControlState fetched) =>
      fetched.copyWith(flags: {...defaultFlags, ...fetched.flags});

  Future<void> _persistCache() =>
      _prefs.setString(_kCacheKey, jsonEncode(_state.toJson()));
}

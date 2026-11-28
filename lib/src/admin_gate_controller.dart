import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'admin_backend.dart';
import 'admin_models.dart';

/// Gates the in-app admin section:
///
/// 1. The entry point stays hidden — e.g. tapping the version row
///    [requiredVersionTaps] times reveals it ([registerVersionTap]).
/// 2. An optional salted SHA-256 PIN confirms the human
///    ([setPin] / [unlockWithPin]).
/// 3. The backend confirms the account's [AdminRole] ([resolveRole]) —
///    taps and PIN alone never grant access to someone whose role is `user`.
///
/// The unlock survives restarts for [sessionTtl], then silently re-locks.
class AdminGateController extends ChangeNotifier {
  static const String _kPinHashKey = 'admin_gate.pin_hash';
  static const String _kPinSaltKey = 'admin_gate.pin_salt';
  static const String _kUnlockedAtKey = 'admin_gate.unlocked_at';

  final AdminBackendAdapter adapter;
  final SharedPreferences _prefs;
  final int requiredVersionTaps;
  final Duration sessionTtl;
  final DateTime Function() _now;

  int _tapCount = 0;
  bool _revealed = false;
  bool _unlocked = false;
  AdminRole _role = AdminRole.user;
  String? _roleUserId;
  bool _isBusy = false;
  String? _lastError;

  AdminGateController._({
    required this.adapter,
    required SharedPreferences prefs,
    required this.requiredVersionTaps,
    required this.sessionTtl,
    required DateTime Function() now,
  })  : _prefs = prefs,
        _now = now {
    final rawUnlockedAt = _prefs.getString(_kUnlockedAtKey);
    final unlockedAt = DateTime.tryParse(rawUnlockedAt ?? '');
    if (unlockedAt != null &&
        _now().toUtc().difference(unlockedAt.toUtc()) < sessionTtl) {
      _unlocked = true;
      _revealed = true;
    }
  }

  static Future<AdminGateController> create({
    required AdminBackendAdapter adapter,
    SharedPreferences? prefs,
    int requiredVersionTaps = 7,
    Duration sessionTtl = const Duration(minutes: 30),
    DateTime Function()? now,
  }) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    return AdminGateController._(
      adapter: adapter,
      prefs: p,
      requiredVersionTaps: requiredVersionTaps < 1 ? 1 : requiredVersionTaps,
      sessionTtl: sessionTtl,
      now: now ?? DateTime.now,
    );
  }

  bool get isRevealed => _revealed;
  bool get isUnlocked => _unlocked;
  bool get hasPin => _prefs.getString(_kPinHashKey) != null;
  AdminRole get role => _role;
  bool get isBusy => _isBusy;
  String? get lastError => _lastError;

  /// True when the admin UI may actually open: gate unlocked AND the
  /// backend-confirmed role is moderator or above.
  bool get canEnterAdmin => _unlocked && _role.canModerate;

  /// Call from the hidden trigger (e.g. the About page version row).
  /// Returns taps still needed; `0` means the gate is now revealed —
  /// if no PIN is set it is also unlocked.
  int registerVersionTap() {
    if (_revealed) return 0;
    _tapCount += 1;
    final remaining = requiredVersionTaps - _tapCount;
    if (remaining > 0) return remaining;
    _revealed = true;
    if (!hasPin) {
      _markUnlocked();
    }
    notifyListeners();
    return 0;
  }

  /// Stores a new salted SHA-256 PIN hash. Raw PINs never touch disk.
  Future<void> setPin(String pin) async {
    final salt = _randomSalt();
    await _prefs.setString(_kPinSaltKey, salt);
    await _prefs.setString(_kPinHashKey, _hashPin(pin, salt));
    notifyListeners();
  }

  Future<void> clearPin() async {
    await _prefs.remove(_kPinHashKey);
    await _prefs.remove(_kPinSaltKey);
    notifyListeners();
  }

  /// Verifies the PIN and unlocks the gate on success.
  Future<bool> unlockWithPin(String pin) async {
    final storedHash = _prefs.getString(_kPinHashKey);
    final salt = _prefs.getString(_kPinSaltKey) ?? '';
    if (storedHash == null || storedHash != _hashPin(pin, salt)) {
      _lastError = 'wrong_pin';
      notifyListeners();
      return false;
    }
    _revealed = true;
    _markUnlocked();
    notifyListeners();
    return true;
  }

  /// Confirms the signed-in account's role with the backend. Cached per
  /// [userId]; pass [force] to re-check after a role change.
  Future<AdminRole> resolveRole(String userId, {bool force = false}) async {
    if (!force && _roleUserId == userId) return _role;
    _isBusy = true;
    _lastError = null;
    notifyListeners();
    try {
      _role = await adapter.fetchRoleFor(userId);
      _roleUserId = userId;
    } catch (err) {
      _role = AdminRole.user;
      _roleUserId = null;
      _lastError = err.toString();
    } finally {
      _isBusy = false;
      notifyListeners();
    }
    return _role;
  }

  /// Hides and re-locks the gate (e.g. on sign-out).
  Future<void> lock() async {
    _tapCount = 0;
    _revealed = false;
    _unlocked = false;
    await _prefs.remove(_kUnlockedAtKey);
    notifyListeners();
  }

  void _markUnlocked() {
    _unlocked = true;
    _prefs.setString(_kUnlockedAtKey, _now().toUtc().toIso8601String());
  }

  String _randomSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64Encode(bytes);
  }

  String _hashPin(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:${pin.trim()}')).toString();
}

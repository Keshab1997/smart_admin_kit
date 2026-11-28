import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smart_admin_kit/smart_admin_kit.dart';

InMemoryAdminAdapter seededAdapter() => InMemoryAdminAdapter(
      seedUsers: const [
        AdminUserRecord(
          id: 'u1',
          displayName: 'Keshab',
          email: 'keshab@example.com',
          role: AdminRole.owner,
        ),
        AdminUserRecord(
          id: 'u2',
          displayName: 'Rahim',
          email: 'rahim@example.com',
        ),
      ],
      remoteState: const RemoteControlState(
        flags: {'new_quiz_ui': true},
      ),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('gate: taps reveal, salted PIN unlocks, backend role decides entry',
      () async {
    final adapter = seededAdapter();
    final gate = await AdminGateController.create(
      adapter: adapter,
      requiredVersionTaps: 3,
    );
    await gate.setPin('4321');

    expect(gate.registerVersionTap(), 2);
    expect(gate.registerVersionTap(), 1);
    expect(gate.registerVersionTap(), 0);
    expect(gate.isRevealed, isTrue);
    expect(gate.isUnlocked, isFalse); // PIN set -> taps alone are not enough

    expect(await gate.unlockWithPin('0000'), isFalse);
    expect(gate.lastError, 'wrong_pin');
    expect(await gate.unlockWithPin('4321'), isTrue);

    // Unlocked but role still `user` -> no admin entry.
    await gate.resolveRole('u2');
    expect(gate.canEnterAdmin, isFalse);

    // Owner account passes.
    await gate.resolveRole('u1', force: true);
    expect(gate.role, AdminRole.owner);
    expect(gate.canEnterAdmin, isTrue);

    await gate.lock();
    expect(gate.isUnlocked, isFalse);
  });

  test('gate: unlock persists across restarts within the session TTL',
      () async {
    final adapter = seededAdapter();
    final prefs = await SharedPreferences.getInstance();
    final gate = await AdminGateController.create(
      adapter: adapter,
      prefs: prefs,
      requiredVersionTaps: 1,
    );
    expect(gate.registerVersionTap(), 0); // no PIN -> unlocked immediately
    expect(gate.isUnlocked, isTrue);

    final restarted = await AdminGateController.create(
      adapter: adapter,
      prefs: prefs,
      requiredVersionTaps: 1,
    );
    expect(restarted.isUnlocked, isTrue);

    final muchLater = await AdminGateController.create(
      adapter: adapter,
      prefs: prefs,
      requiredVersionTaps: 1,
      now: () => DateTime.now().add(const Duration(hours: 2)),
    );
    expect(muchLater.isUnlocked, isFalse); // TTL expired -> silently re-locks
  });

  test('remote: refresh pulls flags, offline keeps last cached state',
      () async {
    final adapter = seededAdapter();
    final prefs = await SharedPreferences.getInstance();
    final remote = await AdminRemoteController.create(
      adapter: adapter,
      prefs: prefs,
      defaultFlags: const {'new_quiz_ui': false, 'beta_banner': false},
    );
    expect(remote.isEnabled('new_quiz_ui'), isFalse); // default before fetch

    expect(await remote.refresh(), isTrue);
    expect(remote.isEnabled('new_quiz_ui'), isTrue);
    expect(remote.isEnabled('beta_banner'), isFalse); // default preserved

    // "Restart" with a broken backend -> cached state still serves.
    final offline = await AdminRemoteController.create(
      adapter: CallbackAdminAdapter(
        onFetchRemoteControl: () async => throw Exception('network down'),
      ),
      prefs: prefs,
      defaultFlags: const {'new_quiz_ui': false},
    );
    expect(offline.isEnabled('new_quiz_ui'), isTrue);
    expect(await offline.refresh(), isFalse);
    expect(offline.lastError, contains('network down'));
    expect(offline.isEnabled('new_quiz_ui'), isTrue); // cache survives failure
  });

  test('remote: admin writes push maintenance/announcement and audit trail',
      () async {
    final adapter = seededAdapter();
    final remote = await AdminRemoteController.create(adapter: adapter);

    await remote.setMaintenance(
      enabled: true,
      message: 'Upgrading',
      messageBn: 'আপগ্রেড চলছে',
      actorId: 'u1',
    );
    await remote.publishAnnouncement(
      const AdminAnnouncement(
        id: 'a1',
        message: 'v2 is live!',
        severity: AnnouncementSeverity.warning,
      ),
      actorId: 'u1',
    );
    await remote.setFlag('beta_banner', true, actorId: 'u1');

    expect(adapter.remoteState.maintenance.enabled, isTrue);
    expect(adapter.remoteState.maintenance.textFor(bangla: true),
        'আপগ্রেড চলছে');
    expect(remote.activeAnnouncement?.id, 'a1');
    expect(adapter.auditEntries.map((e) => e.action),
        containsAll(['maintenance.on', 'announcement.publish', 'flag.set']));

    await remote.clearAnnouncement(actorId: 'u1');
    expect(remote.activeAnnouncement, isNull);
  });

  test('user manager: search, ban and role change are audited', () async {
    final adapter = seededAdapter();
    final manager = AdminUserManager(adapter: adapter, actorId: 'u1');

    await manager.loadUsers(query: 'rahim');
    expect(manager.users.single.id, 'u2');

    expect(await manager.setBanned('u2', true, reason: 'spam'), isTrue);
    expect(await manager.setRole('u2', AdminRole.moderator), isTrue);
    expect(manager.users.single.banned, isTrue);
    expect(manager.users.single.role, AdminRole.moderator);

    // Mutating a user that is not loaded fails cleanly.
    expect(await manager.setBanned('ghost', true), isFalse);
    expect(manager.lastError, contains('ghost'));

    await manager.loadAudit();
    expect(manager.audit.length, 2);
    expect(manager.audit.first.actorId, 'u1');
    expect(manager.audit.map((e) => e.action),
        containsAll(['user.ban', 'user.role']));
  });

  testWidgets('MaintenanceGate blocks users, admin bypass shows the app',
      (tester) async {
    final adapter = seededAdapter();
    final remote = await AdminRemoteController.create(adapter: adapter);
    await remote.setMaintenance(enabled: true, messageBn: 'আপগ্রেড চলছে');

    await tester.pumpWidget(MaterialApp(
      home: MaintenanceGate(
        controller: remote,
        bangla: true,
        strings: const AdminStrings.bn(),
        child: const Text('app-home'),
      ),
    ));
    expect(find.text('app-home'), findsNothing);
    expect(find.text('আপগ্রেড চলছে'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      home: MaintenanceGate(
        controller: remote,
        allowBypass: true,
        child: const Text('app-home'),
      ),
    ));
    expect(find.text('app-home'), findsOneWidget);
  });

  testWidgets('AdminAnnouncementBanner shows and dismisses', (tester) async {
    final adapter = seededAdapter();
    final remote = await AdminRemoteController.create(adapter: adapter);
    await remote.publishAnnouncement(
      const AdminAnnouncement(id: 'a1', message: 'New version!'),
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: AdminAnnouncementBanner(controller: remote),
      ),
    ));
    expect(find.text('New version!'), findsOneWidget);

    await tester.tap(find.text('Dismiss'));
    await tester.pump();
    expect(find.text('New version!'), findsNothing);
  });
}

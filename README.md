# smart_admin_kit

In-app admin section kit for Flutter — role-based admin gate with hidden unlock, remote feature flags & maintenance mode, user management with audit log, and Material 3 EN/বাংলা admin UI over **any** backend:

- **Fail-closed `AdminGateController`** — three layers: hidden reveal (tap the version row N times), optional **salted SHA-256 PIN**, and a **backend-confirmed role** (owner/admin/moderator). Taps and PIN alone never open the admin section for a plain user; unlock persists for a session TTL then silently re-locks
- **`AdminRemoteController`** — offline-first remote control for the whole app: boolean **feature flags**, **maintenance mode** (full-screen takeover with admin bypass) and **announcement banners** — last known state cached in `shared_preferences`, so flags keep working offline
- **`AdminUserManager`** — searchable user list, ban/unban, role changes; **every mutation lands in the audit log** with the acting admin's id
- **Backend-agnostic** — implement `AdminBackendAdapter` once (Firebase, Supabase, REST — pairs naturally with `smart_firebase_kit` / `smart_supabase_kit`), or wire closures via `CallbackAdminAdapter`; `InMemoryAdminAdapter` ships for widget tests
- **Material 3 widgets** — `HiddenAdminUnlockArea`, `MaintenanceGate`, `AdminAnnouncementBanner` (info/warning/critical), `AdminStatCard`, `AdminUserListTile`, `AdminAuditLogView`
- **EN / বাংলা** — `AdminStrings.bn()` flips every label

## Install

```yaml
dependencies:
  smart_admin_kit:
    git:
      url: https://github.com/Keshab1997/smart_admin_kit.git
      ref: main
```

## Quick Start

```dart
import 'package:smart_admin_kit/smart_admin_kit.dart';

// 1) One adapter for your backend (or InMemoryAdminAdapter in tests):
final adapter = CallbackAdminAdapter(
  onFetchRole: (uid) => myApi.roleOf(uid),
  onFetchRemoteControl: () => myApi.remoteControl(),
  onFetchUsers: (query, limit) => myApi.users(query, limit),
  onUpdateUser: (u) => myApi.saveUser(u),
  onSaveRemoteControl: (s) => myApi.saveRemoteControl(s),
  onAppendAudit: (e) => myApi.appendAudit(e),
  onFetchAudit: (limit) => myApi.audit(limit),
);

// 2) Remote flags + maintenance + announcements (refresh on app start):
final remote = await AdminRemoteController.create(
  adapter: adapter,
  defaultFlags: const {'new_quiz_ui': false},
);
await remote.refresh();

runApp(MaterialApp(
  home: MaintenanceGate(                       // blocks users during upgrades
    controller: remote,
    bangla: true,
    strings: const AdminStrings.bn(),
    child: Column(children: [
      AdminAnnouncementBanner(controller: remote, bangla: true),
      Expanded(child: HomeScreen(
        showNewQuizUi: remote.isEnabled('new_quiz_ui'),
      )),
    ]),
  ),
));

// 3) Hidden admin entry — About page version row:
final gate = await AdminGateController.create(adapter: adapter);
HiddenAdminUnlockArea(
  gate: gate,
  onRevealed: () async {
    if (gate.hasPin && !await gate.unlockWithPin(await askPin())) return;
    await gate.resolveRole(currentUserId);
    if (gate.canEnterAdmin) openAdminScreen();
  },
  child: const ListTile(title: Text('Version'), subtitle: Text('1.0.0')),
);

// 4) Inside the admin screen — manage users & steer the app:
final manager = AdminUserManager(adapter: adapter, actorId: currentUserId);
await manager.loadUsers(query: 'rahim');
await manager.setBanned('u2', true, reason: 'spam');       // audited
await manager.setRole('u2', AdminRole.moderator);          // audited

await remote.setMaintenance(
  enabled: true,
  messageBn: 'আপগ্রেড চলছে, একটু পরে আসুন',
  actorId: currentUserId,                                  // audited
);
await remote.setFlag('new_quiz_ui', true, actorId: currentUserId);

// 5) Dashboard & audit UI:
AdminStatCard(label: 'Users', value: '1,204', icon: Icons.people_outline);
AdminUserListTile(user: u, onBanChanged: (b) => manager.setBanned(u.id, b));
AdminAuditLogView(entries: manager.audit);
```

## API

| Symbol | What it does |
|---|---|
| `AdminGateController.create({adapter, requiredVersionTaps, sessionTtl})` | `registerVersionTap`, `setPin`/`clearPin`, `unlockWithPin`, `resolveRole`, `lock`; `canEnterAdmin` is the single gate check |
| `AdminRemoteController.create({adapter, defaultFlags})` | `refresh`, `isEnabled(flag)`, `maintenance`, `activeAnnouncement`; writers: `setFlag`, `setMaintenance`, `publishAnnouncement`, `clearAnnouncement` |
| `AdminUserManager({adapter, actorId})` | `loadUsers(query:)`, `setBanned`, `setRole`, `loadAudit` — all mutations audited |
| `AdminBackendAdapter` / `CallbackAdminAdapter` / `InMemoryAdminAdapter` | backend port, closure wiring, test fake |
| `AdminRole` (+ `canModerate`, `canAdministrate`) | owner / admin / moderator / user |
| `RemoteControlState` / `MaintenanceState` / `AdminAnnouncement` / `AdminUserRecord` / `AdminAuditEntry` | JSON-ready data model |
| `HiddenAdminUnlockArea` / `MaintenanceGate` / `AdminAnnouncementBanner` / `AdminStatCard` / `AdminUserListTile` / `AdminAuditLogView` | drop-in Material 3 UI |
| `AdminStrings` / `AdminStrings.bn()` | all labels, English / বাংলা |

## Backend notes

The kit never talks to a network itself — storage shape is up to your adapter. A simple mapping that works everywhere:

- `remote_control` — single document/row holding `RemoteControlState.toJson()`
- `users` — collection with `role`, `banned` fields (`AdminUserRecord.toJson()`)
- `audit_log` — append-only collection of `AdminAuditEntry.toJson()`

Protect the writer paths server-side (Firestore rules / Supabase RLS): client-side gating is UX, **server-side rules are the security boundary**.

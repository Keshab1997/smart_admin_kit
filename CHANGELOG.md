# Changelog

## 0.1.0

- `AdminGateController` — hidden version-tap reveal, salted SHA-256 PIN unlock with session TTL, backend-confirmed role gate (fail-closed).
- `AdminRemoteController` — offline-first feature flags, maintenance mode and announcements with `shared_preferences` cache and admin-side writers.
- `AdminUserManager` — searchable user list, ban/unban and role changes, every mutation audited with the acting admin's id.
- `AdminBackendAdapter` port with `CallbackAdminAdapter` (closures) and `InMemoryAdminAdapter` (tests/demos).
- Material 3 widgets: `HiddenAdminUnlockArea`, `MaintenanceGate`, `AdminAnnouncementBanner`, `AdminStatCard`, `AdminUserListTile`, `AdminAuditLogView`.
- English / বাংলা strings via `AdminStrings` / `AdminStrings.bn()`.

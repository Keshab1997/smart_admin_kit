import 'package:flutter/material.dart';

import 'admin_gate_controller.dart';
import 'admin_models.dart';
import 'admin_remote_controller.dart';
import 'admin_strings.dart';

/// Wrap the hidden trigger (e.g. the About page version row). Each tap
/// advances [AdminGateController.registerVersionTap]; when the gate is
/// revealed, [onRevealed] fires (open your PIN sheet / admin screen there).
class HiddenAdminUnlockArea extends StatelessWidget {
  final AdminGateController gate;
  final Widget child;
  final VoidCallback? onRevealed;
  final ValueChanged<int>? onTapsRemaining;

  const HiddenAdminUnlockArea({
    super.key,
    required this.gate,
    required this.child,
    this.onRevealed,
    this.onTapsRemaining,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final remaining = gate.registerVersionTap();
        if (remaining == 0) {
          onRevealed?.call();
        } else {
          onTapsRemaining?.call(remaining);
        }
      },
      child: child,
    );
  }
}

/// Full-screen takeover while maintenance mode is on. Admins can bypass it
/// with [allowBypass] so they can verify the app during the window.
class MaintenanceGate extends StatelessWidget {
  final AdminRemoteController controller;
  final Widget child;
  final bool allowBypass;
  final bool bangla;
  final AdminStrings strings;

  const MaintenanceGate({
    super.key,
    required this.controller,
    required this.child,
    this.allowBypass = false,
    this.bangla = false,
    this.strings = const AdminStrings(),
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final maintenance = controller.maintenance;
        if (!maintenance.enabled || allowBypass) return child;
        final scheme = Theme.of(context).colorScheme;
        final body = maintenance.textFor(bangla: bangla).trim();
        return Scaffold(
          backgroundColor: scheme.surface,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.build_circle_outlined,
                      size: 72, color: scheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    strings.maintenanceTitle,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    body.isEmpty ? strings.maintenanceDefaultBody : body,
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Shows the currently active announcement (if any) as a dismissible banner.
class AdminAnnouncementBanner extends StatefulWidget {
  final AdminRemoteController controller;
  final bool bangla;
  final AdminStrings strings;

  const AdminAnnouncementBanner({
    super.key,
    required this.controller,
    this.bangla = false,
    this.strings = const AdminStrings(),
  });

  @override
  State<AdminAnnouncementBanner> createState() =>
      _AdminAnnouncementBannerState();
}

class _AdminAnnouncementBannerState extends State<AdminAnnouncementBanner> {
  String? _dismissedId;

  Color _background(ColorScheme scheme, AnnouncementSeverity severity) {
    switch (severity) {
      case AnnouncementSeverity.critical:
        return scheme.errorContainer;
      case AnnouncementSeverity.warning:
        return scheme.tertiaryContainer;
      case AnnouncementSeverity.info:
        return scheme.secondaryContainer;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final announcement = widget.controller.activeAnnouncement;
        if (announcement == null || announcement.id == _dismissedId) {
          return const SizedBox.shrink();
        }
        final scheme = Theme.of(context).colorScheme;
        return Material(
          color: _background(scheme, announcement.severity),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                Icon(
                  announcement.severity == AnnouncementSeverity.critical
                      ? Icons.error_outline
                      : Icons.campaign_outlined,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    announcement.textFor(bangla: widget.bangla),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => _dismissedId = announcement.id),
                  child: Text(widget.strings.announcementDismiss),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Compact dashboard stat card for the admin home grid.
class AdminStatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final String? caption;

  const AdminStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(label,
                      style: text.labelMedium, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(value, style: text.headlineSmall),
            if (caption != null) ...[
              const SizedBox(height: 4),
              Text(caption!,
                  style:
                      text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}

/// One managed user row: name, email, role chip, ban state and actions.
class AdminUserListTile extends StatelessWidget {
  final AdminUserRecord user;
  final AdminStrings strings;
  final ValueChanged<bool>? onBanChanged;
  final ValueChanged<AdminRole>? onRoleSelected;

  const AdminUserListTile({
    super.key,
    required this.user,
    this.strings = const AdminStrings(),
    this.onBanChanged,
    this.onRoleSelected,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            user.banned ? scheme.errorContainer : scheme.primaryContainer,
        child: Text(
          user.displayName.isEmpty
              ? '?'
              : user.displayName.characters.first.toUpperCase(),
        ),
      ),
      title: Text(user.displayName, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        user.email.isEmpty ? user.id : user.email,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Chip(
            label: Text(
              user.banned
                  ? strings.bannedLabel
                  : strings.roleLabel(user.role.name),
            ),
            labelStyle: Theme.of(context).textTheme.labelSmall,
            backgroundColor: user.banned
                ? scheme.errorContainer
                : scheme.surfaceContainerHighest,
            visualDensity: VisualDensity.compact,
          ),
          PopupMenuButton<String>(
            onSelected: (choice) {
              if (choice == 'ban') {
                onBanChanged?.call(!user.banned);
              } else {
                onRoleSelected?.call(AdminRoleX.parse(choice));
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'ban',
                child: Text(
                  user.banned ? strings.unbanAction : strings.banAction,
                ),
              ),
              const PopupMenuDivider(),
              for (final role in AdminRole.values)
                PopupMenuItem(
                  value: role.name,
                  child: Text(strings.roleLabel(role.name)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Read-only audit log list (who did what, when).
class AdminAuditLogView extends StatelessWidget {
  final List<AdminAuditEntry> entries;
  final AdminStrings strings;

  const AdminAuditLogView({
    super.key,
    required this.entries,
    this.strings = const AdminStrings(),
  });

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(child: Text(strings.emptyListLabel)),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final e = entries[index];
        final when = e.atUtc.toLocal().toString().substring(0, 16);
        return ListTile(
          dense: true,
          leading: const Icon(Icons.history, size: 20),
          title: Text(
            '${e.action}${e.targetId.isEmpty ? '' : ' → ${e.targetId}'}',
          ),
          subtitle: Text(
            '${e.actorId} · $when${e.detail.isEmpty ? '' : ' · ${e.detail}'}',
          ),
        );
      },
    );
  }
}

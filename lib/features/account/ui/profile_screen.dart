import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  String? _backupFeedback;
  bool _isBackupError = false;

  Future<void> _handleSignOut() async {
    final controller = ref.read(sessionControllerProvider.notifier);
    try {
      await controller.signOut();
    } on UnsyncedChangesException catch (e) {
      if (!mounted) return;
      final confirmed = await _confirmUnsyncedSignOut(e.pendingCount);
      if (confirmed == true && mounted) {
        await controller.signOut(force: true);
      }
    }
  }

  Future<bool?> _confirmUnsyncedSignOut(int pendingCount) {
    final l10n = AppLocalizations.of(context)!;
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.signOutUnsyncedTitle),
        content: Text(l10n.signOutUnsyncedMessage(pendingCount)),
        actions: [
          TextButton(
            key: const Key('cancel_sign_out_button'),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('force_sign_out_button'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.actionForceSignOut),
          ),
        ],
      ),
    );
  }

  Future<void> _handleLinkBackup() async {
    final l10n = AppLocalizations.of(context)!;
    final result = await ref
        .read(sessionControllerProvider.notifier)
        .linkBackupGoogleAccount();

    if (!mounted) return;
    setState(() {
      switch (result) {
        case BackupLinkSuccess():
          _backupFeedback = l10n.profileBackupAccountSuccess;
          _isBackupError = false;
        case BackupLinkRejectedHasData():
          _backupFeedback = l10n.profileBackupAccountHasDataError;
          _isBackupError = true;
        case BackupLinkCancelled():
          _backupFeedback = null;
          _isBackupError = false;
        case BackupLinkFailure():
          _backupFeedback = l10n.profileBackupAccountFailed;
          _isBackupError = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final session = ref.watch(sessionControllerProvider);
    final nowUtc = ref.watch(clockProvider).nowUtc();

    final showBackupReminder =
        session != null && session.shouldRemindBackupAccount(nowUtc);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.profileTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (session != null) ...[
                Text(session.name, style: theme.textTheme.headlineMedium),
                const SizedBox(height: 16),
              ],
              if (showBackupReminder) ...[
                Card(
                  color: colorScheme.primary.withValues(alpha: 0.08),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.profileBackupReminderTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.profileBackupReminderBody,
                          key: const Key('backup_reminder_banner'),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                l10n.profileSwitchModeSection,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              _ModeSwitchButton(
                buttonKey: const Key('switch_mode_collector'),
                label: l10n.modeCollectorTitle,
                selected: session?.activeMode == AppMode.collector,
                onPressed: () async {
                  await ref
                      .read(sessionControllerProvider.notifier)
                      .selectMode(AppMode.collector);
                  if (context.mounted) context.go(routeForMode(AppMode.collector));
                },
              ),
              const SizedBox(height: 10),
              _ModeSwitchButton(
                buttonKey: const Key('switch_mode_owner'),
                label: l10n.modeOwnerTitle,
                selected: session?.activeMode == AppMode.owner,
                onPressed: () async {
                  await ref
                      .read(sessionControllerProvider.notifier)
                      .selectMode(AppMode.owner);
                  if (context.mounted) context.go(routeForMode(AppMode.owner));
                },
              ),
              const SizedBox(height: 10),
              _ModeSwitchButton(
                buttonKey: const Key('switch_mode_worker'),
                label: l10n.modeWorkerTitle,
                selected: session?.activeMode == AppMode.worker,
                onPressed: () async {
                  await ref
                      .read(sessionControllerProvider.notifier)
                      .selectMode(AppMode.worker);
                  if (context.mounted) context.go(routeForMode(AppMode.worker));
                },
              ),
              const SizedBox(height: 20),
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  key: const Key('open_devices_tile'),
                  title: Text(l10n.profileDevicesTile),
                  subtitle: Text(l10n.profileDevicesSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(devicesRoute),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.profileBackupAccountTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        session?.backupGoogleEmail != null &&
                                session!.backupGoogleEmail!.isNotEmpty
                            ? l10n.profileBackupAccountLinked(
                                session.backupGoogleEmail!,
                              )
                            : l10n.profileBackupAccountNotLinked,
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (_backupFeedback != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          _backupFeedback!,
                          key: const Key('backup_link_feedback'),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: _isBackupError
                                ? colorScheme.error
                                : colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if (session?.backupGoogleEmail == null ||
                          session!.backupGoogleEmail!.isEmpty) ...[
                        const SizedBox(height: 12),
                        OutlinedButton(
                          key: const Key('link_backup_account_button'),
                          onPressed: _handleLinkBackup,
                          child: Text(
                            l10n.profileBackupAccountLinkButton,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  key: const Key('open_delete_account_tile'),
                  title: Text(
                    l10n.profileDeleteAccountTile,
                    style: const TextStyle(
                      color: Color(0xFFB42318),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(l10n.profileDeleteAccountSubtitle),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(deleteAccountRoute),
                ),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                key: const Key('profile_sign_out_button'),
                onPressed: _handleSignOut,
                child: Text(l10n.profileSignOutButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeSwitchButton extends StatelessWidget {
  final Key buttonKey;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  const _ModeSwitchButton({
    required this.buttonKey,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (selected) {
      return FilledButton(
        key: buttonKey,
        onPressed: onPressed,
        child: Text(label, textAlign: TextAlign.center),
      );
    }
    return OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

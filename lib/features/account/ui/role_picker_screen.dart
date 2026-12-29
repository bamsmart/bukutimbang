import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Role selection screen following `docs/desain/gambar/01-pengepul-Mulai.png`.
class RolePickerScreen extends ConsumerWidget {
  const RolePickerScreen({super.key});

  Future<void> _pickMode(WidgetRef ref, AppMode mode) {
    return ref.read(sessionControllerProvider.notifier).selectMode(mode);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: AppTheme.darkGreenColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - AppTheme.screenPadding * 2,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 16, left: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.scale_outlined,
                            color: AppTheme.highlightAccentColor,
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            l10n.appName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.onPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.rolePickerTitle,
                          style: AppTheme.questionTitleStyle.copyWith(
                            color: AppTheme.onPrimaryColor,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.rolePickerSubtitle,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppTheme.onDarkGreenMutedColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _RoleOptionCard(
                          cardKey: const Key('role_collector_button'),
                          icon: Icons.scale_outlined,
                          title: l10n.roleCollectorTitle,
                          subtitle: l10n.roleCollectorSubtitle,
                          onTap: () => _pickMode(ref, AppMode.collector),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                        _RoleOptionCard(
                          cardKey: const Key('role_worker_button'),
                          icon: Icons.eco_outlined,
                          title: l10n.roleWorkerTitle,
                          subtitle: l10n.roleWorkerSubtitle,
                          onTap: () => _pickMode(ref, AppMode.worker),
                        ),
                        const SizedBox(height: AppTheme.cardGap),
                        _RoleOptionCard(
                          cardKey: const Key('role_owner_button'),
                          icon: Icons.location_on_outlined,
                          title: l10n.roleOwnerTitle,
                          subtitle: l10n.roleOwnerSubtitle,
                          onTap: () => _pickMode(ref, AppMode.owner),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  final Key cardKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _RoleOptionCard({
    required this.cardKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppTheme.surfaceColor,
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: InkWell(
        key: cardKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppTheme.primaryButtonMinHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: AppTheme.lightGreenSurfaceColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    icon,
                    color: AppTheme.primaryColor,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(subtitle, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right,
                  color: AppTheme.secondaryTextColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/core/sync/sync_status_badge.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

/// Mode home placeholder screens until UC-04 (collector) and UC-15 (owner)
/// replace them with full feature screens.
class ModeHomeScreen extends StatelessWidget {
  final AppMode mode;

  const ModeHomeScreen({super.key, required this.mode});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    final (title, hint, contentKey) = switch (mode) {
      AppMode.collector => (
        l10n.modeCollectorTitle,
        l10n.collectorSetupHint,
        const Key('collector_home_screen'),
      ),
      AppMode.owner => (
        l10n.modeOwnerTitle,
        l10n.ownerPlotsHint,
        const Key('owner_home_screen'),
      ),
      AppMode.worker => (
        l10n.modeWorkerTitle,
        l10n.workerWaitingHint,
        const Key('worker_home_screen'),
      ),
    };

    return Scaffold(
      key: contentKey,
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            key: const Key('open_profile_button'),
            tooltip: l10n.profileTitle,
            icon: const Icon(Icons.person),
            onPressed: () => context.push(profileRoute),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SyncStatusBadge(),
              const SizedBox(height: AppTheme.cardGap),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    hint,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

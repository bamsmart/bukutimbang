import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/sync/rejected_upload_repository.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lists server-rejected uploads stored in `kiriman_ditolak` with human-readable
/// Indonesian reasons (`UC-02-T2`).
class ActionRequiredScreen extends ConsumerWidget {
  const ActionRequiredScreen({super.key});

  Future<void> _markResolved(WidgetRef ref, String id) async {
    final db = ref.read(databaseProvider);
    final repo = ref.read(rejectedUploadRepositoryProvider);
    final now = ref.read(clockProvider).nowIsoUtc();
    await repo.markResolved(db, id: id, resolvedAt: now);
    ref.invalidate(openRejectedUploadsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final itemsAsync = ref.watch(openRejectedUploadsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.actionRequiredTitle)),
      body: SafeArea(
        child: itemsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: Text(error.toString(), style: theme.textTheme.bodyLarge),
          ),
          data: (items) {
            if (items.isEmpty) {
              return Padding(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      l10n.actionRequiredEmpty,
                      key: const Key('action_required_empty_text'),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ),
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: AppTheme.cardGap),
              itemBuilder: (context, index) {
                final item = items[index];
                return Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: AppTheme.errorBackgroundColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Text(
                            item.reason,
                            key: Key('rejected_reason_${item.id}'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.errorColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          '${item.table} • ${item.rejectedAt}',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          key: Key('resolve_rejected_${item.id}'),
                          onPressed: () => _markResolved(ref, item.id),
                          child: Text(l10n.actionRequiredMarkDone),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

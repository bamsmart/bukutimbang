import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:go_router/go_router.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/collector_home/ui/collector_home_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Loaded snapshot for [BusinessSettingsScreen].
class BusinessSettingsData {
  final Business business;
  final List<WeighingLocation> locations;
  final List<QualityGrade> qualities;
  final List<ChangeHistoryEntry> history;

  const BusinessSettingsData({
    required this.business,
    required this.locations,
    required this.qualities,
    required this.history,
  });
}

final businessSettingsDataProvider =
    FutureProvider.family<BusinessSettingsData?, String>((
      ref,
      businessId,
    ) async {
      final session = ref.watch(sessionControllerProvider);
      if (session == null) return null;
      final repo = ref.watch(businessRepositoryProvider);
      final business = await repo.getPrimaryBusiness(session.accountId);
      if (business == null) return null;
      final locations = await repo.listLocations(business.id);
      final qualities = await repo.listQualities(business.id);
      final history = await repo.listChangeHistory(business.id);
      return BusinessSettingsData(
        business: business,
        locations: locations,
        qualities: qualities,
        history: history,
      );
    });

/// Business settings screen with rename audit history (`riwayat_perubahan`)
/// and safe location/quality deactivation when already used in receipts (`K2`,
/// `K3`, `UC-04-T4`).
class BusinessSettingsScreen extends ConsumerStatefulWidget {
  final String businessId;

  const BusinessSettingsScreen({super.key, required this.businessId});

  @override
  ConsumerState<BusinessSettingsScreen> createState() =>
      _BusinessSettingsScreenState();
}

class _BusinessSettingsScreenState
    extends ConsumerState<BusinessSettingsScreen> {
  final _nameController = TextEditingController();
  final _newLocationController = TextEditingController();
  final _newQualityController = TextEditingController();
  bool _initializedName = false;

  @override
  void dispose() {
    _nameController.dispose();
    _newLocationController.dispose();
    _newQualityController.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(businessSettingsDataProvider(widget.businessId));
    ref.invalidate(collectorHomeDataProvider);
  }

  Future<void> _rename(Business business) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _nameController.text.trim().isEmpty) return;

    await ref
        .read(businessRepositoryProvider)
        .renameBusiness(
          businessId: business.id,
          newName: _nameController.text,
          actorAccountId: session.accountId,
          deviceCode: session.deviceCode,
        );
    _refresh();
  }

  Future<void> _addLocation(String businessId) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _newLocationController.text.trim().isEmpty) return;

    await ref
        .read(businessRepositoryProvider)
        .addLocation(
          businessId: businessId,
          name: _newLocationController.text,
          actorAccountId: session.accountId,
          deviceCode: session.deviceCode,
        );
    _newLocationController.clear();
    _refresh();
  }

  Future<void> _addQuality(String businessId) async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _newQualityController.text.trim().isEmpty) return;

    await ref
        .read(businessRepositoryProvider)
        .addQuality(
          businessId: businessId,
          name: _newQualityController.text,
          actorAccountId: session.accountId,
          deviceCode: session.deviceCode,
        );
    _newQualityController.clear();
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider);
    final dataAsync = ref.watch(
      businessSettingsDataProvider(widget.businessId),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.businessSettingsTitle)),
      body: SafeArea(
        child: dataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: Text(e.toString()),
          ),
          data: (data) {
            if (data == null) return const SizedBox.shrink();
            if (!_initializedName) {
              _nameController.text = data.business.name;
              _initializedName = true;
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Price Plans shortcut (UC-06) ────────────────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Column(
                      children: [
                        ListTile(
                          key: const Key('settings_open_prices_tile'),
                          leading: const Icon(Icons.payments_outlined),
                          title: Text(l10n.businessSettingsPricesTile),
                          subtitle: Text(l10n.businessSettingsPricesSubtitle),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push(
                            pricesCalendarRoute,
                            extra: data.business.id,
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          key: const Key('settings_open_deductions_tile'),
                          leading: const Icon(Icons.percent_outlined),
                          title: Text(l10n.businessSettingsDeductionsTile),
                          subtitle: Text(
                            l10n.businessSettingsDeductionsSubtitle,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push(
                            deductionsRoute,
                            extra: data.business.id,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  // ── Business Name ───────────────────────────────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            key: const Key('settings_business_name_field'),
                            controller: _nameController,
                            decoration: InputDecoration(
                              labelText: l10n.createBusinessNameLabel,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            key: const Key('settings_save_name_button'),
                            onPressed: _nameController.text.trim().isNotEmpty
                                ? () => _rename(data.business)
                                : null,
                            child: Text(l10n.businessSettingsRenameButton),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  // ── Locations (`tempat`) ────────────────────────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.businessSettingsLocationsTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          for (final loc in data.locations)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      loc.isActive
                                          ? loc.name
                                          : '${loc.name} (${l10n.businessSettingsInactiveBadge})',
                                      style: theme.textTheme.bodyLarge,
                                    ),
                                  ),
                                  if (loc.isActive)
                                    loc.isUsedInReceipts
                                        ? OutlinedButton(
                                            key: Key(
                                              'deactivate_location_${loc.id}',
                                            ),
                                            onPressed: session == null
                                                ? null
                                                : () async {
                                                    await ref
                                                        .read(
                                                          businessRepositoryProvider,
                                                        )
                                                        .deactivateLocation(
                                                          locationId: loc.id,
                                                          businessId:
                                                              data.business.id,
                                                          actorAccountId:
                                                              session.accountId,
                                                          deviceCode:
                                                              session.deviceCode,
                                                        );
                                                    _refresh();
                                                  },
                                            child: Text(
                                              l10n.businessSettingsDeactivateButton,
                                            ),
                                          )
                                        : OutlinedButton(
                                            key: Key(
                                              'delete_location_${loc.id}',
                                            ),
                                            onPressed: () async {
                                              await ref
                                                  .read(
                                                    businessRepositoryProvider,
                                                  )
                                                  .deleteLocation(loc.id);
                                              _refresh();
                                            },
                                            child: Text(
                                              l10n.businessSettingsDeleteButton,
                                            ),
                                          ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const Key('add_location_field'),
                                  controller: _newLocationController,
                                  decoration: InputDecoration(
                                    hintText:
                                        l10n.businessSettingsAddLocationHint,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                key: const Key('add_location_button'),
                                onPressed: () => _addLocation(data.business.id),
                                child: Text(l10n.businessSettingsAddButton),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  // ── Qualities (`kualitas`) ──────────────────────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.businessSettingsQualitiesTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          for (final quality in data.qualities)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      quality.isActive
                                          ? quality.name
                                          : '${quality.name} (${l10n.businessSettingsInactiveBadge})',
                                      style: theme.textTheme.bodyLarge,
                                    ),
                                  ),
                                  if (quality.isActive)
                                    quality.isUsedInReceipts
                                        ? OutlinedButton(
                                            key: Key(
                                              'deactivate_quality_${quality.id}',
                                            ),
                                            onPressed: session == null
                                                ? null
                                                : () async {
                                                    await ref
                                                        .read(
                                                          businessRepositoryProvider,
                                                        )
                                                        .deactivateQuality(
                                                          qualityId: quality.id,
                                                          businessId:
                                                              data.business.id,
                                                          actorAccountId:
                                                              session.accountId,
                                                          deviceCode:
                                                              session.deviceCode,
                                                        );
                                                    _refresh();
                                                  },
                                            child: Text(
                                              l10n.businessSettingsDeactivateButton,
                                            ),
                                          )
                                        : OutlinedButton(
                                            key: Key(
                                              'delete_quality_${quality.id}',
                                            ),
                                            onPressed: () async {
                                              await ref
                                                  .read(
                                                    businessRepositoryProvider,
                                                  )
                                                  .deleteQuality(quality.id);
                                              _refresh();
                                            },
                                            child: Text(
                                              l10n.businessSettingsDeleteButton,
                                            ),
                                          ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  key: const Key('add_quality_field'),
                                  controller: _newQualityController,
                                  decoration: InputDecoration(
                                    hintText:
                                        l10n.businessSettingsAddQualityHint,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                key: const Key('add_quality_button'),
                                onPressed: () => _addQuality(data.business.id),
                                child: Text(l10n.businessSettingsAddButton),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  // ── Change history (`riwayat_perubahan`) ────────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.businessSettingsHistoryTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          if (data.history.isEmpty)
                            Text(
                              l10n.businessSettingsHistoryEmpty,
                              style: theme.textTheme.bodyMedium,
                            )
                          else
                            for (final entry in data.history)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(
                                  '${entry.table}.${entry.column}: ${entry.oldValue ?? '-'} → ${entry.newValue ?? '-'}',
                                  key: Key('history_${entry.id}'),
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  OutlinedButton.icon(
                    key: const Key('open_staff_management_button'),
                    icon: const Icon(Icons.badge_outlined),
                    label: Text(l10n.staffScreenTitle),
                    onPressed: () => context.push(
                      staffListRoute,
                      extra: data.business.id,
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  OutlinedButton.icon(
                    key: const Key('open_factory_sales_button'),
                    icon: const Icon(Icons.local_shipping_outlined),
                    label: Text(l10n.factorySalesScreenTitle),
                    onPressed: () => context.push(
                      factorySalesRoute,
                      extra: data.business.id,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

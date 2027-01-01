import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Loaded state for [DeductionsScreen].
class DeductionsScreenData {
  final Business business;
  final List<DeductionRule> rules;

  /// Names of the members, qualities and places used by [rules], by id.
  final Map<String, String> scopeNames;

  const DeductionsScreenData({
    required this.business,
    required this.rules,
    this.scopeNames = const {},
  });
}

final deductionsScreenDataProvider =
    FutureProvider.family<DeductionsScreenData?, String>((
      ref,
      businessId,
    ) async {
      final session = ref.watch(sessionControllerProvider);
      if (session == null) return null;
      final businessRepo = ref.watch(businessRepositoryProvider);
      final deductionRepo = ref.watch(deductionRepositoryProvider);
      final memberRepo = ref.watch(memberRepositoryProvider);

      final business = await businessRepo.getPrimaryBusiness(session.accountId);
      if (business == null) return null;
      final rules = await deductionRepo.listRules(businessId: business.id);
      return DeductionsScreenData(
        business: business,
        rules: rules,
        scopeNames: {
          if (rules.any((r) => r.memberId != null))
            for (final m
                in await memberRepo.listMembers(
                  businessId: business.id,
                  activeOnly: false,
                ))
              m.id: m.name,
          if (rules.any((r) => r.qualityId != null))
            for (final q in await businessRepo.listQualities(business.id))
              q.id: q.name,
          if (rules.any((r) => r.locationId != null))
            for (final l in await businessRepo.listLocations(business.id))
              l.id: l.name,
        },
      );
    });

/// Deduction rules list + rounding/override/limit settings (`UC-07-T4`, `UC-07-T5`).
class DeductionsScreen extends ConsumerStatefulWidget {
  final String businessId;

  const DeductionsScreen({
    super.key,
    required this.businessId,
  });

  @override
  ConsumerState<DeductionsScreen> createState() => _DeductionsScreenState();
}

class _DeductionsScreenState extends ConsumerState<DeductionsScreen> {
  bool _initialized = false;
  int _roundingGram = 0;
  bool _canOverride = true;
  final _maxLimitController = TextEditingController();
  bool _isSavingSettings = false;

  @override
  void dispose() {
    _maxLimitController.dispose();
    super.dispose();
  }

  void _syncFromBusiness(Business business) {
    if (_initialized) return;
    _roundingGram = business.roundingGram;
    _canOverride = business.canOverrideDeduction;
    if (business.maxDeductionBp != null) {
      final whole = business.maxDeductionBp! ~/ 100;
      final frac = business.maxDeductionBp! % 100;
      _maxLimitController.text = frac == 0 ? '$whole' : '$whole,$frac';
    }
    _initialized = true;
  }

  int? _parsePercentToBp(String raw) {
    final clean = raw.trim().replaceAll(',', '.');
    if (clean.isEmpty) return null;
    final parts = clean.split('.');
    if (parts.length > 2) return null;
    final whole = int.tryParse(parts[0].isEmpty ? '0' : parts[0]);
    if (whole == null || whole < 0) return null;
    var fracBp = 0;
    if (parts.length == 2 && parts[1].isNotEmpty) {
      final fracStr = parts[1].padRight(2, '0').substring(0, 2);
      final parsedFrac = int.tryParse(fracStr);
      if (parsedFrac == null || parsedFrac < 0) return null;
      fracBp = parsedFrac;
    }
    return whole * 100 + fracBp;
  }

  String _formatRuleValue(AppLocalizations l10n, DeductionRule rule) {
    return switch (rule.method) {
      DeductionMethod.percent => () {
        final whole = rule.value ~/ 100;
        final frac = rule.value % 100;
        if (frac == 0) return '$whole%';
        final fracStr = frac.toString().padLeft(2, '0').replaceAll(RegExp(r'0+$'), '');
        return '$whole,$fracStr%';
      }(),
      DeductionMethod.gramPerWeighing => formatKg(rule.value),
      DeductionMethod.gramPerSack =>
        '${formatKg(rule.value)} (${l10n.deductionMethodPerSack})',
    };
  }

  /// Who or what the rule is for, for example `Anggota: Budi`.
  String _scopeLabel(
    AppLocalizations l10n,
    DeductionRule rule,
    Map<String, String> names,
  ) {
    final parts = [
      for (final (label, id) in [
        (l10n.deductionScopeMember, rule.memberId),
        (l10n.deductionScopeQuality, rule.qualityId),
        (l10n.deductionScopeLocation, rule.locationId),
      ])
        if (id != null)
          names[id] == null ? label : '$label: ${names[id]}',
    ];
    return parts.isEmpty ? l10n.deductionScopeBusiness : parts.join(', ');
  }

  Future<void> _saveSettings(Business business) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;

    final maxBp = _canOverride ? _parsePercentToBp(_maxLimitController.text) : null;
    setState(() => _isSavingSettings = true);
    try {
      await ref
          .read(deductionRepositoryProvider)
          .updateBusinessDeductionSettings(
            businessId: business.id,
            roundingGram: _roundingGram,
            canOverrideDeduction: _canOverride,
            maxDeductionBp: maxBp,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      if (!mounted) return;
      _initialized = false;
      ref.invalidate(deductionsScreenDataProvider(widget.businessId));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.deductionsSettingsSavedMessage)),
      );
    } finally {
      if (mounted) setState(() => _isSavingSettings = false);
    }
  }

  Future<void> _openAddForm(String businessId) async {
    final saved = await context.push<bool>(
      deductionFormRoute,
      extra: businessId,
    );
    if (saved == true) {
      ref.invalidate(deductionsScreenDataProvider(widget.businessId));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final dataAsync = ref.watch(deductionsScreenDataProvider(widget.businessId));

    return Scaffold(
      key: const Key('deductions_screen'),
      appBar: AppBar(title: Text(l10n.deductionsTitle)),
      body: SafeArea(
        child: dataAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: Text(e.toString()),
          ),
          data: (data) {
            if (data == null) return const SizedBox.shrink();
            _syncFromBusiness(data.business);

            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Rules list ──────────────────────────────────────────
                  if (data.rules.isEmpty)
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          l10n.deductionsEmpty,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    )
                  else
                    for (final rule in data.rules) ...[
                      Card(
                        margin: const EdgeInsets.only(bottom: AppTheme.cardGap),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rule.name,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _scopeLabel(l10n, rule, data.scopeNames),
                                      key: Key('deduction_scope_${rule.id}'),
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    Text(
                                      rule.validUntil == null
                                          ? rule.validFrom
                                          : '${rule.validFrom} s/d ${rule.validUntil}',
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                _formatRuleValue(l10n, rule),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: AppTheme.primaryColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  const SizedBox(height: AppTheme.cardGap),
                  // ── Rounding & Override settings (UC-07-T5) ─────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.deductionsSettingsTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.deductionsRoundingLabel,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                key: const Key('rounding_0'),
                                label: Text(l10n.deductionsRoundingNone),
                                selected: _roundingGram == 0,
                                onSelected: (_) =>
                                    setState(() => _roundingGram = 0),
                              ),
                              ChoiceChip(
                                key: const Key('rounding_100'),
                                label: Text(l10n.deductionsRounding100g),
                                selected: _roundingGram == 100,
                                onSelected: (_) =>
                                    setState(() => _roundingGram = 100),
                              ),
                              ChoiceChip(
                                key: const Key('rounding_1000'),
                                label: Text(l10n.deductionsRounding1000g),
                                selected: _roundingGram == 1000,
                                onSelected: (_) =>
                                    setState(() => _roundingGram = 1000),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SwitchListTile(
                            key: const Key('deductions_allow_override_switch'),
                            contentPadding: EdgeInsets.zero,
                            title: Text(l10n.deductionsAllowOverrideLabel),
                            subtitle: Text(l10n.deductionsAllowOverrideSubtitle),
                            value: _canOverride,
                            onChanged: (val) =>
                                setState(() => _canOverride = val),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const Key('deductions_max_limit_field'),
                            controller: _maxLimitController,
                            enabled: _canOverride,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: l10n.deductionsMaxLimitLabel,
                              hintText: l10n.deductionsMaxLimitHint,
                            ),
                          ),
                          const SizedBox(height: 14),
                          OutlinedButton(
                            key: const Key('deductions_save_settings_button'),
                            onPressed: _isSavingSettings
                                ? null
                                : () => _saveSettings(data.business),
                            child: Text(l10n.deductionsSaveSettingsButton),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: dataAsync.maybeWhen(
        data: (data) => data == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.screenPadding),
                  child: FilledButton(
                    key: const Key('deductions_add_button'),
                    onPressed: () => _openAddForm(data.business.id),
                    child: Text(l10n.deductionsAddButton),
                  ),
                ),
              ),
        orElse: () => null,
      ),
    );
  }
}

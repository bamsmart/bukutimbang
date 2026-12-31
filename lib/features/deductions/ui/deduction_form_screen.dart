import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/business/data/business_repository.dart';
import 'package:bukutimbang/features/business/domain/business_models.dart';
import 'package:bukutimbang/features/deductions/data/deduction_repository.dart';
import 'package:bukutimbang/features/deductions/domain/deduction_models.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/prices/domain/price_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum _DeductionScopeType { business, location, quality, member }

class DeductionFormData {
  final List<WeighingLocation> locations;
  final List<QualityGrade> qualities;
  final List<Member> members;

  const DeductionFormData({
    required this.locations,
    required this.qualities,
    required this.members,
  });
}

final deductionFormDataProvider =
    FutureProvider.family<DeductionFormData, String>((ref, businessId) async {
      final businessRepo = ref.watch(businessRepositoryProvider);
      final memberRepo = ref.watch(memberRepositoryProvider);
      final locations = (await businessRepo.listLocations(businessId))
          .where((l) => l.isActive)
          .toList(growable: false);
      final qualities = (await businessRepo.listQualities(businessId))
          .where((q) => q.isActive)
          .toList(growable: false);
      final members = await memberRepo.listForWeighingPicker(
        businessId: businessId,
      );
      return DeductionFormData(
        locations: locations,
        qualities: qualities,
        members: members,
      );
    });

/// Form screen to create/replace a deduction rule with live 100 kg preview
/// (`UC-07-T4`).
class DeductionFormScreen extends ConsumerStatefulWidget {
  final String businessId;

  const DeductionFormScreen({
    super.key,
    required this.businessId,
  });

  @override
  ConsumerState<DeductionFormScreen> createState() =>
      _DeductionFormScreenState();
}

class _DeductionFormScreenState extends ConsumerState<DeductionFormScreen> {
  final _nameController = TextEditingController();
  final _valueController = TextEditingController();
  late final TextEditingController _validFromController;

  DeductionMethod _method = DeductionMethod.percent;
  _DeductionScopeType _scope = _DeductionScopeType.business;
  String? _selectedLocationId;
  String? _selectedQualityId;
  String? _selectedMemberId;
  String? _errorMessage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _validFromController = TextEditingController(
      text: formatYmdDate(ref.read(clockProvider).localToday()),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _valueController.dispose();
    _validFromController.dispose();
    super.dispose();
  }

  /// Parses decimal input into integer basis points (for percent) or grams
  /// (for kg) without using `double`.
  int? _parseValueInt() {
    final clean = _valueController.text.trim().replaceAll(',', '.');
    if (clean.isEmpty) return null;
    final parts = clean.split('.');
    if (parts.length > 2) return null;
    final whole = int.tryParse(parts[0].isEmpty ? '0' : parts[0]);
    if (whole == null || whole < 0) return null;

    if (_method == DeductionMethod.percent) {
      var fracBp = 0;
      if (parts.length == 2 && parts[1].isNotEmpty) {
        final padded = parts[1].padRight(2, '0').substring(0, 2);
        final parsed = int.tryParse(padded);
        if (parsed == null || parsed < 0) return null;
        fracBp = parsed;
      }
      final total = whole * 100 + fracBp;
      return total <= 10000 ? total : null;
    } else {
      var fracGram = 0;
      if (parts.length == 2 && parts[1].isNotEmpty) {
        final padded = parts[1].padRight(3, '0').substring(0, 3);
        final parsed = int.tryParse(padded);
        if (parsed == null || parsed < 0) return null;
        fracGram = parsed;
      }
      return whole * 1000 + fracGram;
    }
  }

  DeductionCalculationResult? _preview100Kg() {
    final val = _parseValueInt();
    if (val == null) return null;
    try {
      return calculateDeductions(
        brutoGram: 100000,
        taraGram: 0,
        sackCount: 2,
        deductions: [
          DeductionInput(
            name: _nameController.text.trim().isEmpty
                ? 'Potongan'
                : _nameController.text.trim(),
            method: _method,
            value: val,
          ),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;

    final name = _nameController.text.trim();
    final value = _parseValueInt();
    final validFrom = _validFromController.text.trim();
    if (name.isEmpty || value == null || parseYmdDate(validFrom) == null) {
      setState(() => _errorMessage = l10n.deductionFormInvalidError);
      return;
    }

    setState(() {
      _errorMessage = null;
      _isSaving = true;
    });

    try {
      await ref
          .read(deductionRepositoryProvider)
          .saveRule(
            businessId: widget.businessId,
            locationId: _scope == _DeductionScopeType.location
                ? _selectedLocationId
                : null,
            qualityId: _scope == _DeductionScopeType.quality
                ? _selectedQualityId
                : null,
            memberId: _scope == _DeductionScopeType.member
                ? _selectedMemberId
                : null,
            name: name,
            method: _method,
            value: value,
            validFrom: validFrom,
            actorAccountId: session.accountId,
            deviceCode: session.deviceCode,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.deductionFormSavedMessage)),
      );
      Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final formAsync = ref.watch(deductionFormDataProvider(widget.businessId));
    final preview = _preview100Kg();

    return Scaffold(
      key: const Key('deduction_form_screen'),
      appBar: AppBar(title: Text(l10n.deductionFormTitle)),
      body: SafeArea(
        child: formAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(AppTheme.screenPadding),
            child: Text(e.toString()),
          ),
          data: (formData) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Live 100 kg example card ────────────────────────────
                  Container(
                    key: const Key('deduction_example_card'),
                    decoration: BoxDecoration(
                      color: AppTheme.darkGreenColor,
                      borderRadius: BorderRadius.circular(
                        AppTheme.numberCardRadius,
                      ),
                    ),
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.deductionFormExampleTitle,
                          style: const TextStyle(
                            color: AppTheme.onDarkGreenMutedColor,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          preview != null
                              ? l10n.deductionFormExampleLine(
                                  formatKg(preview.totalDeductionGram),
                                  formatKg(preview.nettoGram),
                                )
                              : l10n.deductionFormExampleLine(
                                  formatKg(0),
                                  formatKg(100000),
                                ),
                          key: const Key('deduction_example_text'),
                          style: const TextStyle(
                            color: AppTheme.highlightAccentColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  // ── Name, Method, Value ─────────────────────────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            key: const Key('deduction_name_field'),
                            controller: _nameController,
                            decoration: InputDecoration(
                              labelText: l10n.deductionFormNameLabel,
                              hintText: l10n.deductionFormNameHint,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.deductionFormMethodLabel,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                key: const Key('method_percent'),
                                label: Text(l10n.deductionMethodPercent),
                                selected: _method == DeductionMethod.percent,
                                onSelected: (_) => setState(
                                  () => _method = DeductionMethod.percent,
                                ),
                              ),
                              ChoiceChip(
                                key: const Key('method_per_weighing'),
                                label: Text(l10n.deductionMethodPerWeighing),
                                selected:
                                    _method == DeductionMethod.gramPerWeighing,
                                onSelected: (_) => setState(
                                  () => _method = DeductionMethod.gramPerWeighing,
                                ),
                              ),
                              ChoiceChip(
                                key: const Key('method_per_sack'),
                                label: Text(l10n.deductionMethodPerSack),
                                selected:
                                    _method == DeductionMethod.gramPerSack,
                                onSelected: (_) => setState(
                                  () => _method = DeductionMethod.gramPerSack,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('deduction_value_field'),
                            controller: _valueController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: _method == DeductionMethod.percent
                                  ? l10n.deductionFormValuePercentLabel
                                  : l10n.deductionFormValueKgLabel,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            key: const Key('deduction_valid_from_field'),
                            controller: _validFromController,
                            decoration: InputDecoration(
                              labelText: l10n.deductionFormValidFromLabel,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  // ── Scope selector ──────────────────────────────────────
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.deductionFormScopeLabel,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ChoiceChip(
                                label: Text(l10n.deductionScopeBusiness),
                                selected: _scope == _DeductionScopeType.business,
                                onSelected: (_) => setState(
                                  () => _scope = _DeductionScopeType.business,
                                ),
                              ),
                              if (formData.locations.isNotEmpty)
                                ChoiceChip(
                                  label: Text(l10n.deductionScopeLocation),
                                  selected:
                                      _scope == _DeductionScopeType.location,
                                  onSelected: (_) => setState(() {
                                    _scope = _DeductionScopeType.location;
                                    _selectedLocationId ??=
                                        formData.locations.first.id;
                                  }),
                                ),
                              if (formData.qualities.isNotEmpty)
                                ChoiceChip(
                                  label: Text(l10n.deductionScopeQuality),
                                  selected:
                                      _scope == _DeductionScopeType.quality,
                                  onSelected: (_) => setState(() {
                                    _scope = _DeductionScopeType.quality;
                                    _selectedQualityId ??=
                                        formData.qualities.first.id;
                                  }),
                                ),
                              if (formData.members.isNotEmpty)
                                ChoiceChip(
                                  label: Text(l10n.deductionScopeMember),
                                  selected:
                                      _scope == _DeductionScopeType.member,
                                  onSelected: (_) => setState(() {
                                    _scope = _DeductionScopeType.member;
                                    _selectedMemberId ??=
                                        formData.members.first.id;
                                  }),
                                ),
                            ],
                          ),
                          if (_scope == _DeductionScopeType.location &&
                              formData.locations.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedLocationId,
                              items: formData.locations
                                  .map(
                                    (l) => DropdownMenuItem(
                                      value: l.id,
                                      child: Text(l.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedLocationId = v),
                            ),
                          ],
                          if (_scope == _DeductionScopeType.quality &&
                              formData.qualities.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedQualityId,
                              items: formData.qualities
                                  .map(
                                    (q) => DropdownMenuItem(
                                      value: q.id,
                                      child: Text(q.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedQualityId = v),
                            ),
                          ],
                          if (_scope == _DeductionScopeType.member &&
                              formData.members.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            DropdownButtonFormField<String>(
                              initialValue: _selectedMemberId,
                              items: formData.members
                                  .map(
                                    (m) => DropdownMenuItem(
                                      value: m.id,
                                      child: Text(m.name),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) =>
                                  setState(() => _selectedMemberId = v),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: AppTheme.cardGap),
                    Container(
                      key: const Key('deduction_form_error'),
                      decoration: BoxDecoration(
                        color: AppTheme.errorBackgroundColor,
                        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
                      ),
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: AppTheme.errorColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: FilledButton(
            key: const Key('deduction_save_button'),
            onPressed: _isSaving ? null : _save,
            child: Text(l10n.deductionFormSaveButton),
          ),
        ),
      ),
    );
  }
}

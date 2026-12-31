import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 3-step plot registration wizard styled after `V2-KebunBaru.dc.html`
/// (`UC-15-T3`, `T7`).
///
/// Key rule: NO default share-crop percentage. When `workerSetupMode != self`
/// and `wageMode == shareCrop`, the owner MUST explicitly select a preset or
/// type a valid percentage (0–100%) before saving.
class RegisterPlotScreen extends ConsumerStatefulWidget {
  const RegisterPlotScreen({super.key});

  @override
  ConsumerState<RegisterPlotScreen> createState() => _RegisterPlotScreenState();
}

class _RegisterPlotScreenState extends ConsumerState<RegisterPlotScreen> {
  final _plotNameController = TextEditingController();
  final _areaController = TextEditingController();
  final _plantingYearController = TextEditingController();
  final _idleDaysController =
      TextEditingController(text: '$defaultMaxIdleDays');
  final _remitDaysController =
      TextEditingController(text: '$defaultMaxRemitDays');
  final _collectionLatController = TextEditingController();
  final _collectionLngController = TextEditingController();
  final _workerNameController = TextEditingController();
  final _customPercentController = TextEditingController();

  int _step = 0; // 0: Kebun, 1: Penggarap, 2: Bagi hasil
  PlotCommodity _commodity = PlotCommodity.rubber;
  bool _alreadyProducing = true;
  WorkerSetupMode _workerSetupMode = WorkerSetupMode.withApp;
  String? _selectedKnownWorkerAccountId;
  WageMode _wageMode = WageMode.shareCrop;
  int? _selectedShareBp; // Strictly null by default (`UC-15` rule)!
  SharePaymentMethod _paymentMethod = SharePaymentMethod.viaWorker;
  String? _paperPhotoPath;

  List<KnownWorkerOption> _knownWorkers = const [];
  String? _errorText;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadKnownWorkers();
  }

  @override
  void dispose() {
    _plotNameController.dispose();
    _areaController.dispose();
    _plantingYearController.dispose();
    _idleDaysController.dispose();
    _remitDaysController.dispose();
    _collectionLatController.dispose();
    _collectionLngController.dispose();
    _workerNameController.dispose();
    _customPercentController.dispose();
    super.dispose();
  }

  Future<void> _loadKnownWorkers() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;
    try {
      final list = await ref
          .read(plotRepositoryProvider)
          .listKnownWorkers(session.accountId);
      if (!mounted) return;
      setState(() => _knownWorkers = list);
    } catch (_) {
      // Ignore when repository isn't wired in isolated widget tests.
    }
  }

  int? get _effectiveShareBp {
    if (_workerSetupMode == WorkerSetupMode.self ||
        _wageMode == WageMode.wage) {
      return shareFullOwnerBp;
    }
    if (_selectedShareBp != null) return _selectedShareBp;
    return parsePercentToBp(_customPercentController.text);
  }

  bool _validateStep1(AppLocalizations l10n) {
    if (_plotNameController.text.trim().isEmpty) {
      setState(() => _errorText = l10n.plotsNameLabel);
      return false;
    }
    final m2 = parseHectaresToM2(_areaController.text);
    if (m2 == null || m2 <= 0) {
      setState(() => _errorText = l10n.plotsAreaHint);
      return false;
    }
    setState(() => _errorText = null);
    return true;
  }

  bool _validateStep2(AppLocalizations l10n) {
    if (_workerSetupMode != WorkerSetupMode.self &&
        _workerNameController.text.trim().isEmpty) {
      setState(() => _errorText = l10n.plotsWorkerNameLabel);
      return false;
    }
    setState(() => _errorText = null);
    return true;
  }

  bool _validateStep3(AppLocalizations l10n) {
    if (_effectiveShareBp == null) {
      setState(() => _errorText = l10n.plotsPercentRequiredError);
      return false;
    }
    setState(() => _errorText = null);
    return true;
  }

  Future<void> _onPrimaryPressed() async {
    final l10n = AppLocalizations.of(context)!;
    if (_step == 0) {
      if (_validateStep1(l10n)) {
        setState(() => _step = 1);
      }
      return;
    }
    if (_step == 1) {
      if (!_validateStep2(l10n)) return;
      if (_workerSetupMode == WorkerSetupMode.self) {
        await _submit();
      } else {
        setState(() => _step = 2);
      }
      return;
    }
    if (_validateStep3(l10n)) {
      await _submit();
    }
  }

  Future<void> _submit() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null || _busy) return;
    final l10n = AppLocalizations.of(context)!;

    final areaM2 = parseHectaresToM2(_areaController.text);
    final shareBp = _effectiveShareBp;
    if (areaM2 == null || shareBp == null) {
      setState(() => _errorText = l10n.plotsPercentRequiredError);
      return;
    }

    final plantingYear = int.tryParse(_plantingYearController.text.trim());
    final idleDays =
        int.tryParse(_idleDaysController.text.trim()) ?? defaultMaxIdleDays;
    final remitDays =
        int.tryParse(_remitDaysController.text.trim()) ?? defaultMaxRemitDays;
    final colLat = double.tryParse(
      _collectionLatController.text.trim().replaceAll(',', '.'),
    );
    final colLng = double.tryParse(
      _collectionLngController.text.trim().replaceAll(',', '.'),
    );

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final result = await ref
          .read(plotRepositoryProvider)
          .registerPlotWithTenancy(
            ownerAccountId: session.accountId,
            ownerName: session.name,
            deviceCode: session.deviceCode,
            plotName: _plotNameController.text.trim(),
            commodity: _commodity,
            areaM2: areaM2,
            plantingYear: plantingYear,
            alreadyProducing: _alreadyProducing,
            maxIdleDays: idleDays,
            maxRemitDays: remitDays,
            collectionLat: colLat,
            collectionLng: colLng,
            workerSetupMode: _workerSetupMode,
            workerName: _workerNameController.text.trim(),
            knownWorkerAccountId: _selectedKnownWorkerAccountId,
            wageMode: _wageMode,
            ownerShareBp: shareBp,
            paymentMethod: _paymentMethod,
            agreementPhotoPath: _paperPhotoPath,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.plotsSavedSuccess)),
      );
      Navigator.of(context).pop(result);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _takePaperPhoto() async {
    final photo = await pickPhotoOrExplain(
      context,
      () => ref.read(evidencePhotoPickerProvider).pick(fromCamera: true),
    );
    if (photo != null && mounted) {
      setState(() => _paperPhotoPath = photo.localPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final totalSteps = _workerSetupMode == WorkerSetupMode.self ? 2 : 3;

    final primaryLabel = switch (_step) {
      0 => l10n.plotsNextButton,
      1 => _workerSetupMode == WorkerSetupMode.self
          ? l10n.plotsSavePlotButton
          : l10n.plotsNextButton,
      _ => _workerSetupMode == WorkerSetupMode.withApp
          ? l10n.plotsSaveAndInviteButton
          : l10n.plotsSavePlotButton,
    };

    return Scaffold(
      key: const Key('register_plot_screen'),
      appBar: AppBar(
        title: Text('${l10n.plotsRegisterTitle} (${_step + 1}/$totalSteps)'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_step == 0) _buildStep1(l10n, theme),
                    if (_step == 1) _buildStep2(l10n, theme),
                    if (_step == 2) _buildStep3(l10n, theme),
                    if (_errorText != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        key: const Key('register_plot_error'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.errorBackgroundColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _errorText!,
                          style: const TextStyle(
                            color: AppTheme.errorColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: Row(
                children: [
                  if (_step > 0) ...[
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('register_plot_back_button'),
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _step--;
                                  _errorText = null;
                                }),
                        child: Text(l10n.plotsBackButton),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      key: const Key('register_plot_primary_button'),
                      onPressed: _busy ? null : _onPrimaryPressed,
                      child: Text(primaryLabel),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep1(AppLocalizations l10n, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.plotsStep1Question, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 14),
        TextField(
          key: const Key('plot_name_field'),
          controller: _plotNameController,
          decoration: InputDecoration(
            labelText: l10n.plotsNameLabel,
            hintText: l10n.plotsNameHint,
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<PlotCommodity>(
          key: const Key('plot_commodity_selector'),
          segments: [
            ButtonSegment(
              value: PlotCommodity.rubber,
              label: Text(l10n.commodityRubber),
            ),
            ButtonSegment(
              value: PlotCommodity.oilPalm,
              label: Text(l10n.commodityOilPalm),
            ),
          ],
          selected: {_commodity},
          onSelectionChanged: (sel) => setState(() => _commodity = sel.first),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('plot_area_field'),
          controller: _areaController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.plotsAreaLabel,
            hintText: l10n.plotsAreaHint,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('plot_planting_year_field'),
          controller: _plantingYearController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(labelText: l10n.plotsPlantingYearLabel),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          key: const Key('plot_producing_switch'),
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.plotsAlreadyProducingLabel),
          value: _alreadyProducing,
          onChanged: (v) => setState(() => _alreadyProducing = v),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('plot_idle_days_field'),
                controller: _idleDaysController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: l10n.plotsMaxIdleDaysLabel,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('plot_remit_days_field'),
                controller: _remitDaysController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: l10n.plotsMaxRemitDaysLabel,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(l10n.plotsCollectionPointTitle, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const Key('plot_collection_lat_field'),
                controller: _collectionLatController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: InputDecoration(
                  labelText: l10n.plotsCollectionLatLabel,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const Key('plot_collection_lng_field'),
                controller: _collectionLngController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: InputDecoration(
                  labelText: l10n.plotsCollectionLngLabel,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep2(AppLocalizations l10n, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.plotsStep2Question, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 12),
        RadioGroup<WorkerSetupMode>(
          groupValue: _workerSetupMode,
          onChanged: (v) {
            if (v == null) return;
            setState(() {
              _workerSetupMode = v;
              _errorText = null;
            });
          },
          child: Column(
            children: [
              RadioListTile<WorkerSetupMode>(
                key: const Key('worker_mode_with_app'),
                value: WorkerSetupMode.withApp,
                title: Text(l10n.plotsWorkerModeWithApp),
              ),
              RadioListTile<WorkerSetupMode>(
                key: const Key('worker_mode_self'),
                value: WorkerSetupMode.self,
                title: Text(l10n.plotsWorkerModeSelf),
              ),
              RadioListTile<WorkerSetupMode>(
                key: const Key('worker_mode_no_phone'),
                value: WorkerSetupMode.noPhone,
                title: Text(l10n.plotsWorkerModeNoPhone),
              ),
            ],
          ),
        ),
        if (_workerSetupMode != WorkerSetupMode.self) ...[
          if (_knownWorkers.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              l10n.plotsKnownWorkersTitle,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final w in _knownWorkers)
                  ActionChip(
                    label: Text(w.workerName),
                    onPressed: () => setState(() {
                      _workerNameController.text = w.workerName;
                      _selectedKnownWorkerAccountId = w.workerAccountId;
                    }),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            key: const Key('plot_worker_name_field'),
            controller: _workerNameController,
            decoration: InputDecoration(labelText: l10n.plotsWorkerNameLabel),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('plot_paper_photo_button'),
            onPressed: _busy ? null : _takePaperPhoto,
            icon: const Icon(Icons.photo_camera_outlined),
            label: Text(
              _paperPhotoPath != null
                  ? l10n.plotsPaperPhotoAttached
                  : l10n.plotsPaperPhotoButton,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStep3(AppLocalizations l10n, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.plotsStep3Question, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 12),
        SegmentedButton<WageMode>(
          key: const Key('plot_wage_mode_selector'),
          segments: [
            ButtonSegment(
              value: WageMode.shareCrop,
              label: Text(l10n.plotsWageModeShare),
            ),
            ButtonSegment(
              value: WageMode.wage,
              label: Text(l10n.plotsWageModeWage),
            ),
          ],
          selected: {_wageMode},
          onSelectionChanged: (sel) => setState(() {
            _wageMode = sel.first;
            _errorText = null;
          }),
        ),
        if (_wageMode == WageMode.shareCrop) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _presetChip(
                key: const Key('preset_half'),
                label: l10n.plotsPresetHalf,
                bp: sharePresetHalfBp,
              ),
              _presetChip(
                key: const Key('preset_third'),
                label: l10n.plotsPresetThird,
                bp: sharePresetThirdBp,
              ),
              _presetChip(
                key: const Key('preset_quarter'),
                label: l10n.plotsPresetQuarter,
                bp: sharePresetQuarterBp,
              ),
              _presetChip(
                key: const Key('preset_two_fifths'),
                label: l10n.plotsPresetTwoFifths,
                bp: sharePresetTwoFifthsBp,
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('plot_custom_percent_field'),
            controller: _customPercentController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {
              _selectedShareBp = null;
              _errorText = null;
            }),
            decoration: InputDecoration(
              labelText: l10n.plotsCustomPercentLabel,
            ),
          ),
        ],
        const SizedBox(height: 16),
        SegmentedButton<SharePaymentMethod>(
          key: const Key('plot_payment_method_selector'),
          segments: [
            ButtonSegment(
              value: SharePaymentMethod.viaWorker,
              label: Text(l10n.plotsPayMethodViaWorker),
            ),
            ButtonSegment(
              value: SharePaymentMethod.separate,
              label: Text(l10n.plotsPayMethodSeparate),
            ),
          ],
          selected: {_paymentMethod},
          onSelectionChanged: (sel) =>
              setState(() => _paymentMethod = sel.first),
        ),
      ],
    );
  }

  Widget _presetChip({
    required Key key,
    required String label,
    required int bp,
  }) {
    final selected = _selectedShareBp == bp;
    return ChoiceChip(
      key: key,
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() {
        _selectedShareBp = bp;
        _customPercentController.clear();
        _errorText = null;
      }),
    );
  }
}

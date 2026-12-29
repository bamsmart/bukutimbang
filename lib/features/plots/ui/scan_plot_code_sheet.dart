import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/plots/data/plot_receipt_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_allocation.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_qr.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Injectable QR scanner hook so Android camera scanning and widget tests can
/// supply scanned QR strings without platform plugin crashes (`UC-16-T2`).
abstract interface class PlotQrScanner {
  Future<String?> scanQrCode();
}

final plotQrScannerProvider = Provider<PlotQrScanner?>((ref) => null);

/// Public key provider for verifying scanned QR payloads offline (`UC-16-T1`).
/// Overridable in tests with a test keypair.
final plotQrPublicKeyHexProvider = Provider<String>(
  (ref) => defaultPlotQrPublicKeyHex,
);

/// Bottom-sheet / screen allowing a collector to scan one or more plot QR
/// codes (or type the alphanumeric code manually), split kg across plots per
/// R5, and preview ONLY the plot name + debt-deduction cap (`UC-16-T2`, `T3`).
///
/// SECURITY RULE (`UC-16`): NEVER displays `ownerShareBp` percentage or plot
/// history to the collector!
class ScanPlotCodeSheet extends ConsumerStatefulWidget {
  final PlotCommodity businessCommodity;
  final int totalNettoGram;
  final int? totalValueRupiah;
  final String collectorAccountId;
  final List<PlotAllocationInput> initialAllocations;

  const ScanPlotCodeSheet({
    super.key,
    required this.businessCommodity,
    required this.totalNettoGram,
    this.totalValueRupiah,
    required this.collectorAccountId,
    this.initialAllocations = const [],
  });

  @override
  ConsumerState<ScanPlotCodeSheet> createState() => _ScanPlotCodeSheetState();
}

class _ScanPlotCodeSheetState extends ConsumerState<ScanPlotCodeSheet> {
  final _manualController = TextEditingController();
  final List<SignedPlotQrPayload> _scannedPlots = [];
  final Map<String, TextEditingController> _kgControllers = {};
  String? _errorText;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final init in widget.initialAllocations) {
      final payload = SignedPlotQrPayload(
        code: init.plotCode ?? '',
        plotId: init.plotId,
        tenancyId: init.tenancyId,
        plotName: init.plotName,
        commodity: init.commodity,
        ownerShareBp: init.ownerShareBp,
        issuedAtIso: '',
      );
      _scannedPlots.add(payload);
      _kgControllers[init.tenancyId] = TextEditingController(
        text: formatKg(init.nettoGram, withUnit: false),
      );
    }
  }

  @override
  void dispose() {
    _manualController.dispose();
    for (final c in _kgControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _scanWithCamera() async {
    final scanner = ref.read(plotQrScannerProvider);
    if (scanner == null) return;
    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final raw = await scanner.scanQrCode();
      if (!mounted || raw == null || raw.trim().isEmpty) return;
      _handleScannedQrString(raw);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _handleScannedQrString(String rawQr) {
    final l10n = AppLocalizations.of(context)!;
    final pubKeyHex = ref.read(plotQrPublicKeyHexProvider);
    final result = verifySignedPlotQr(
      rawQr,
      publicKeyHex: pubKeyHex,
      expectedCommodity: widget.businessCommodity,
    );
    if (!result.isValid) {
      setState(() {
        _errorText =
            result.rejectionReason == PlotQrRejectionReason.commodityMismatch
            ? l10n.plotScanCommodityMismatchError
            : l10n.plotScanInvalidCodeError;
      });
      return;
    }
    _addPayload(result.payload!);
  }

  Future<void> _submitManualCode() async {
    final raw = _manualController.text.trim();
    if (raw.isEmpty) return;

    // Allow pasting a full signed QR string OR typing an 8-10 char code.
    if (raw.startsWith('$plotQrPrefix.')) {
      _handleScannedQrString(raw);
      _manualController.clear();
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });
    try {
      final payload = await ref
          .read(plotReceiptRepositoryProvider)
          .resolveTypedPlotCode(raw);
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      if (payload == null) {
        setState(() => _errorText = l10n.plotScanInvalidCodeError);
        return;
      }
      if (payload.commodity != widget.businessCommodity) {
        setState(() => _errorText = l10n.plotScanCommodityMismatchError);
        return;
      }
      _addPayload(payload);
      _manualController.clear();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _addPayload(SignedPlotQrPayload payload) {
    if (_scannedPlots.any((p) => p.tenancyId == payload.tenancyId)) {
      return;
    }
    setState(() {
      _errorText = null;
      _scannedPlots.add(payload);
      if (_scannedPlots.length == 1) {
        _kgControllers[payload.tenancyId] = TextEditingController(
          text: formatKg(widget.totalNettoGram, withUnit: false),
        );
      } else {
        _kgControllers[payload.tenancyId] = TextEditingController();
      }
    });
  }

  void _removePlot(String tenancyId) {
    setState(() {
      _scannedPlots.removeWhere((p) => p.tenancyId == tenancyId);
      _kgControllers.remove(tenancyId)?.dispose();
      if (_scannedPlots.length == 1) {
        _kgControllers[_scannedPlots.first.tenancyId]?.text = formatKg(
          widget.totalNettoGram,
          withUnit: false,
        );
      }
    });
  }

  List<PlotAllocationInput>? _buildInputs() {
    if (_scannedPlots.isEmpty) return const [];

    final inputs = <PlotAllocationInput>[];
    for (final p in _scannedPlots) {
      final gram = _scannedPlots.length == 1
          ? widget.totalNettoGram
          : parseKgToGram(_kgControllers[p.tenancyId]?.text ?? '');
      if (gram == null || gram <= 0) return null;
      inputs.add(
        PlotAllocationInput(
          plotId: p.plotId,
          tenancyId: p.tenancyId,
          plotName: p.plotName,
          commodity: p.commodity,
          ownerShareBp: p.ownerShareBp,
          nettoGram: gram,
          sameParty: p.isSameParty(widget.collectorAccountId),
          plotCode: p.code,
        ),
      );
    }
    final sum = inputs.fold<int>(0, (s, e) => s + e.nettoGram);
    if (sum != widget.totalNettoGram) return null;
    return inputs;
  }

  int? _previewDebtCap() {
    final totalValue = widget.totalValueRupiah;
    if (totalValue == null) return null;
    final inputs = _buildInputs();
    if (inputs == null || inputs.isEmpty) return null;
    final allocated = allocateReceiptToPlots(
      totalNettoGram: widget.totalNettoGram,
      totalValueRupiah: totalValue,
      allocations: inputs,
    );
    return computeMaxDebtDeductionForLinkedPlots(
      totalValueRupiah: totalValue,
      allocations: allocated,
    );
  }

  void _confirm() {
    final l10n = AppLocalizations.of(context)!;
    final inputs = _buildInputs();
    if (inputs == null) {
      setState(() {
        _errorText = l10n.plotScanSplitKgMismatchError(
          formatKg(widget.totalNettoGram),
        );
      });
      return;
    }
    Navigator.of(context).pop(inputs);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scanner = ref.watch(plotQrScannerProvider);
    final debtCap = _previewDebtCap();

    return Scaffold(
      key: const Key('scan_plot_code_screen'),
      appBar: AppBar(title: Text(l10n.plotScanTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (scanner != null) ...[
                FilledButton.icon(
                  key: const Key('scan_plot_qr_camera_button'),
                  onPressed: _busy ? null : _scanWithCamera,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(l10n.plotScanCameraButton),
                ),
                const SizedBox(height: AppTheme.cardGap),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('manual_plot_code_field'),
                      controller: _manualController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: l10n.plotScanManualLabel,
                        hintText: l10n.plotScanManualHint,
                      ),
                      onSubmitted: (_) => _submitManualCode(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('manual_plot_code_add_button'),
                    onPressed: _busy ? null : _submitManualCode,
                    child: Text(l10n.plotScanAddCodeButton),
                  ),
                ],
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Container(
                  key: const Key('plot_scan_error_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.errorBackgroundColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _errorText!,
                    style: const TextStyle(
                      color: AppTheme.errorColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppTheme.cardGap),
              if (_scannedPlots.length > 1) ...[
                Text(
                  '${l10n.plotScanSplitKgTitle} (${formatKg(widget.totalNettoGram)})',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
              ],
              Expanded(
                child: ListView.separated(
                  itemCount: _scannedPlots.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTheme.cardGap),
                  itemBuilder: (context, index) {
                    final plot = _scannedPlots[index];
                    final isSame = plot.isSameParty(widget.collectorAccountId);
                    return Card(
                      key: Key('scanned_plot_card_${plot.tenancyId}'),
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    plot.plotName,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                if (isSame)
                                  Container(
                                    key: Key('same_party_badge_${plot.tenancyId}'),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.warningBackgroundColor,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      l10n.plotScanSamePartyBadge,
                                      style: const TextStyle(
                                        color: AppTheme.warningTextColor,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                IconButton(
                                  onPressed: () => _removePlot(plot.tenancyId),
                                  icon: const Icon(Icons.close),
                                ),
                              ],
                            ),
                            if (_scannedPlots.length > 1) ...[
                              const SizedBox(height: 8),
                              TextField(
                                key: Key('split_kg_field_${plot.tenancyId}'),
                                controller: _kgControllers[plot.tenancyId],
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: const InputDecoration(
                                  suffixText: 'kg',
                                ),
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (debtCap != null) ...[
                Container(
                  key: const Key('plot_scan_debt_cap_banner'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.lightGreenSurfaceColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    l10n.plotScanDebtCapLabel(formatRupiah(debtCap)),
                    style: const TextStyle(
                      color: AppTheme.darkGreenColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: AppTheme.cardGap),
              ],
              FilledButton(
                key: const Key('confirm_plot_links_button'),
                onPressed: _scannedPlots.isEmpty ? null : _confirm,
                child: Text(l10n.plotScanConfirmButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

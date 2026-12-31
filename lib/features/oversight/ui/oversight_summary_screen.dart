import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/oversight/data/oversight_repository.dart';
import 'package:bukutimbang/features/oversight/domain/oversight_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OversightSummaryArgs {
  final String plotId;
  final String plotName;
  final ThreeMonthFactualSummary? preloadedSummary;
  final List<FieldCheckRecord>? preloadedChecks;
  final PriceReference? preloadedPriceRef;

  const OversightSummaryArgs({
    required this.plotId,
    required this.plotName,
    this.preloadedSummary,
    this.preloadedChecks,
    this.preloadedPriceRef,
  });
}

/// Owner-only oversight screen (`UC-18-T6`, `T7`, `T11`):
/// - Price reference (`acuan_harga`)
/// - Monthly random checks (`cek_lapangan`) with Cocok / Beda / Tidak terhubung
/// - Purely factual 3-month summary (NEVER contains "curang" or honesty scores)
/// - Graduated manual escalation advice (never auto-executed)
class OversightSummaryScreen extends ConsumerStatefulWidget {
  final OversightSummaryArgs args;

  const OversightSummaryScreen({super.key, required this.args});

  @override
  ConsumerState<OversightSummaryScreen> createState() =>
      _OversightSummaryScreenState();
}

class _OversightSummaryScreenState
    extends ConsumerState<OversightSummaryScreen> {
  final _priceRefController = TextEditingController();
  ThreeMonthFactualSummary? _summary;
  List<FieldCheckRecord> _checks = const [];
  PriceReference? _priceRef;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.args.preloadedSummary != null) {
      _summary = widget.args.preloadedSummary;
      _checks = widget.args.preloadedChecks ?? const [];
      _priceRef = widget.args.preloadedPriceRef;
      if (_priceRef != null) {
        _priceRefController.text = _priceRef!.pricePerKg.toString();
      }
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final repo = ref.read(oversightRepositoryProvider);
      final summary = await repo.loadThreeMonthSummary(
        plotId: widget.args.plotId,
      );
      final checks = await repo.listFieldChecksForPlot(widget.args.plotId);
      final refPrice = await repo.getLatestPriceReference(widget.args.plotId);
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _checks = checks;
        _priceRef = refPrice;
        if (refPrice != null) {
          _priceRefController.text = refPrice.pricePerKg.toString();
        }
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _priceRefController.dispose();
    super.dispose();
  }

  Future<void> _savePriceReference() async {
    final price = int.tryParse(
          _priceRefController.text.replaceAll(RegExp(r'[^0-9]'), ''),
        ) ??
        0;
    if (price <= 0) return;
    final session = ref.read(sessionControllerProvider);
    final now = ref.read(clockProvider).localToday();
    final todayYmd =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final saved = await ref.read(oversightRepositoryProvider).savePriceReference(
          plotId: widget.args.plotId,
          actorAccountId: session?.accountId ?? 'owner-local',
          deviceCode: session?.deviceCode ?? 'local-hp',
          dateYmd: todayYmd,
          pricePerKg: price,
        );
    if (!mounted) return;
    setState(() => _priceRef = saved);
  }

  Future<void> _recordOutcome(String checkId, FieldCheckOutcome outcome) async {
    final session = ref.read(sessionControllerProvider);
    final updated =
        await ref.read(oversightRepositoryProvider).recordFieldCheckOutcome(
              fieldCheckId: checkId,
              actorAccountId: session?.accountId ?? 'owner-local',
              deviceCode: session?.deviceCode ?? 'local-hp',
              outcome: outcome,
            );
    if (!mounted) return;
    setState(() {
      _checks = _checks.map((c) => c.id == checkId ? updated : c).toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final summary = _summary;
    final escalation =
        summary == null ? EscalationAdviceLevel.none : suggestEscalationAdvice(summary);

    return Scaffold(
      key: const Key('oversight_summary_screen'),
      appBar: AppBar(title: Text(l10n.oversightScreenTitle)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.oversightPriceRefTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (_priceRef != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${formatRupiah(_priceRef!.pricePerKg)}/kg (${formatDateForPeople(_priceRef!.dateYmd)})',
                          ),
                        ],
                        const SizedBox(height: 8),
                        TextField(
                          key: const Key('price_ref_field'),
                          controller: _priceRefController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: l10n.oversightPriceRefFieldLabel,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 56,
                          child: FilledButton(
                            key: const Key('save_price_ref_button'),
                            onPressed: _savePriceReference,
                            child: Text(l10n.oversightSavePriceRefButton),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.oversightRandomCheckTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        for (final c in _checks)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.selectedAt.substring(0, 10)),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    OutlinedButton(
                                      onPressed: () => _recordOutcome(
                                        c.id,
                                        FieldCheckOutcome.match,
                                      ),
                                      child: Text(l10n.oversightCheckMatchButton),
                                    ),
                                    OutlinedButton(
                                      onPressed: () => _recordOutcome(
                                        c.id,
                                        FieldCheckOutcome.different,
                                      ),
                                      child: Text(
                                        l10n.oversightCheckDifferentButton,
                                      ),
                                    ),
                                    OutlinedButton(
                                      onPressed: () => _recordOutcome(
                                        c.id,
                                        FieldCheckOutcome.unreachable,
                                      ),
                                      child: Text(
                                        l10n.oversightCheckUnreachableButton,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (summary != null) ...[
                  const SizedBox(height: 16),
                  Card(
                    key: const Key('three_month_summary_card'),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.oversightSummaryTitle,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          for (final line in summary.toFactualLines())
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  const Icon(Icons.circle, size: 8),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(line)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (escalation != EscalationAdviceLevel.none) ...[
                  const SizedBox(height: 16),
                  Card(
                    key: const Key('escalation_advice_card'),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.oversightEscalationTitle,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(l10n.oversightEscalationStep1),
                          if (escalation ==
                                  EscalationAdviceLevel
                                      .step2SeparateAndDoubleCheck ||
                              escalation ==
                                  EscalationAdviceLevel
                                      .step3VisitAndRenegotiate) ...[
                            const SizedBox(height: 4),
                            Text(l10n.oversightEscalationStep2),
                          ],
                          if (escalation ==
                              EscalationAdviceLevel
                                  .step3VisitAndRenegotiate) ...[
                            const SizedBox(height: 4),
                            Text(l10n.oversightEscalationStep3),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

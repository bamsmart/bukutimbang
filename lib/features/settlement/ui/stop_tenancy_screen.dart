import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_lifecycle.dart';
import 'package:bukutimbang/features/settlement/data/settlement_repository.dart';
import 'package:bukutimbang/features/settlement/domain/settlement_calculator.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class StopTenancyArgs {
  final String plotId;
  final String tenancyId;
  final String plotName;
  final String workerName;
  final bool isOwner;
  final String? stopRequestedAtIso;
  final String actorAccountId;
  final String deviceCode;

  const StopTenancyArgs({
    required this.plotId,
    required this.tenancyId,
    required this.plotName,
    required this.workerName,
    required this.isOwner,
    this.stopRequestedAtIso,
    required this.actorAccountId,
    required this.deviceCode,
  });
}

/// Screen for stopping a tenancy (owner: terminate/resign/deceased; worker:
/// Ajukan berhenti + cancel/finalize after 14d) and tracking `barang_kebun`
/// (`UC-24-T3`, `T7`).
class StopTenancyScreen extends ConsumerStatefulWidget {
  final StopTenancyArgs args;
  final List<PlotItemRecord>? preloadedItems;

  const StopTenancyScreen({
    super.key,
    required this.args,
    this.preloadedItems,
  });

  @override
  ConsumerState<StopTenancyScreen> createState() => _StopTenancyScreenState();
}

class _StopTenancyScreenState extends ConsumerState<StopTenancyScreen> {
  TenancyStopReason _reason = TenancyStopReason.terminated;
  final _stopDateCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _itemCtrl = TextEditingController();
  List<PlotItemRecord> _items = const [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _stopDateCtrl.text = formatYmdUtc(ref.read(clockProvider).localToday());
    if (widget.preloadedItems != null) {
      _items = widget.preloadedItems!;
    } else {
      _loadItems();
    }
  }

  Future<void> _loadItems() async {
    final list = await ref
        .read(settlementRepositoryProvider)
        .listPlotItems(widget.args.tenancyId);
    if (!mounted) return;
    setState(() => _items = list);
  }

  @override
  void dispose() {
    _stopDateCtrl.dispose();
    _noteCtrl.dispose();
    _itemCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitStop() async {
    setState(() => _saving = true);
    try {
      final repo = ref.read(settlementRepositoryProvider);
      if (widget.args.isOwner) {
        await repo.initiateOwnerStopTenancy(
          tenancyId: widget.args.tenancyId,
          stopDateYmd: _stopDateCtrl.text.trim(),
          reasonType: _reason,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
        );
      } else {
        await repo.requestStopTenancy(
          tenancyId: widget.args.tenancyId,
          proposedStopDateYmd: _stopDateCtrl.text.trim(),
          actorAccountId: widget.args.actorAccountId,
          deviceCode: widget.args.deviceCode,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addItem() async {
    if (_itemCtrl.text.trim().isEmpty) return;
    await ref.read(settlementRepositoryProvider).addPlotItem(
      plotId: widget.args.plotId,
      tenancyId: widget.args.tenancyId,
      itemName: _itemCtrl.text.trim(),
      actorAccountId: widget.args.actorAccountId,
      deviceCode: widget.args.deviceCode,
    );
    _itemCtrl.clear();
    await _loadItems();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hasPendingRequest = widget.args.stopRequestedAtIso != null &&
        widget.args.stopRequestedAtIso!.isNotEmpty;

    return Scaffold(
      key: const Key('stop_tenancy_screen'),
      appBar: AppBar(
        title: Text(
          widget.args.isOwner
              ? l10n.settlementStopScreenTitle
              : l10n.settlementRequestStopTitle,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(widget.args.plotName),
              subtitle: Text(widget.args.workerName),
            ),
          ),
          const SizedBox(height: 12),
          if (hasPendingRequest) ...[
            Card(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(l10n.settlementUnansweredWarning),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              key: const Key('cancel_stop_request_button'),
              onPressed: () async {
                await ref.read(settlementRepositoryProvider).cancelStopRequest(
                  tenancyId: widget.args.tenancyId,
                  actorAccountId: widget.args.actorAccountId,
                );
                if (context.mounted) Navigator.of(context).pop(true);
              },
              child: Text(l10n.settlementCancelRequestButton),
            ),
            const SizedBox(height: 8),
            FilledButton(
              key: const Key('finalize_unanswered_stop_button'),
              onPressed: () async {
                await ref
                    .read(settlementRepositoryProvider)
                    .finalizeUnansweredStopAfter14Days(
                      tenancyId: widget.args.tenancyId,
                      actorAccountId: widget.args.actorAccountId,
                      deviceCode: widget.args.deviceCode,
                    );
                if (context.mounted) Navigator.of(context).pop(true);
              },
              child: Text(l10n.settlementFinalizeUnansweredButton),
            ),
            const SizedBox(height: 16),
          ],
          if (widget.args.isOwner) ...[
            RadioGroup<TenancyStopReason>(
              groupValue: _reason,
              onChanged: (v) {
                if (v != null) setState(() => _reason = v);
              },
              child: Column(
                children: [
                  RadioListTile(
                    title: Text(l10n.settlementStopTypeTerminate),
                    value: TenancyStopReason.terminated,
                  ),
                  RadioListTile(
                    title: Text(l10n.settlementStopTypeResign),
                    value: TenancyStopReason.resigned,
                  ),
                  RadioListTile(
                    title: Text(l10n.settlementStopTypeDeceased),
                    value: TenancyStopReason.deceased,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            key: const Key('stop_date_field'),
            controller: _stopDateCtrl,
            decoration: InputDecoration(
              labelText: l10n.settlementStopDateLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('stop_reason_note_field'),
            controller: _noteCtrl,
            decoration: InputDecoration(
              labelText: l10n.settlementStopReasonLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.settlementPlotItemsTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final item in _items)
            Card(
              key: Key('plot_item_${item.id}'),
              child: ListTile(
                title: Text(item.name),
                trailing: item.isReturned
                    ? Chip(label: Text(l10n.settlementItemReturnedBadge))
                    : TextButton(
                        onPressed: () async {
                          await ref
                              .read(settlementRepositoryProvider)
                              .markPlotItemReturned(item.id);
                          await _loadItems();
                        },
                        child: Text(l10n.settlementMarkReturnedButton),
                      ),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _itemCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.settlementAddItemLabel,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _addItem,
                child: Text(l10n.settlementAddItemButton),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 56,
            child: FilledButton(
              key: const Key('submit_stop_tenancy_button'),
              onPressed: _saving ? null : _submitStop,
              child: Text(
                widget.args.isOwner
                    ? l10n.settlementStartStopButton
                    : l10n.settlementSubmitRequestButton,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

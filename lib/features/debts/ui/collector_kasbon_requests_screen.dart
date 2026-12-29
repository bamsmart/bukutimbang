import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/photo_capture_service.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/debts/data/collector_kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/data/kasbon_repository.dart';
import 'package:bukutimbang/features/kasbon/domain/kasbon_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CollectorKasbonRequestsArgs {
  final String businessId;
  final List<CollectorKasbonItem>? preloadedItems;
  final Future<String?> Function(PhotoOrigin origin)? onPickPhoto;

  const CollectorKasbonRequestsArgs({
    required this.businessId,
    this.preloadedItems,
    this.onPickPhoto,
  });
}

/// Collector screen showing member kasbon requests (`UC-34-T1`):
/// - Displays member's current debt balance, nearest due date, and 3-month
///   receipt total.
/// - Collector approves full/partial, rejects with reason, marks handed over,
///   and optionally attaches append-only agreement photos.
/// - Zero fields for interest, penalty, or mandatory selling exclusivity.
class CollectorKasbonRequestsScreen extends ConsumerStatefulWidget {
  final CollectorKasbonRequestsArgs args;

  const CollectorKasbonRequestsScreen({super.key, required this.args});

  @override
  ConsumerState<CollectorKasbonRequestsScreen> createState() =>
      _CollectorKasbonRequestsScreenState();
}

class _CollectorKasbonRequestsScreenState
    extends ConsumerState<CollectorKasbonRequestsScreen> {
  List<CollectorKasbonItem> _items = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.args.preloadedItems != null) {
      _items = widget.args.preloadedItems!;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final list = await ref
          .read(collectorKasbonRepositoryProvider)
          .listCollectorKasbonRequests(widget.args.businessId);
      if (!mounted) return;
      setState(() {
        _items = list;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  String _statusLabel(AppLocalizations l10n, KasbonStatus status) {
    return switch (status) {
      KasbonStatus.requested => l10n.kasbonStatusRequested,
      KasbonStatus.approved => l10n.kasbonStatusApproved,
      KasbonStatus.rejected => l10n.kasbonStatusRejected,
      KasbonStatus.cancelled => l10n.kasbonStatusCancelled,
      KasbonStatus.expired => l10n.kasbonStatusExpired,
      KasbonStatus.handedOver => l10n.kasbonStatusHandedOver,
      KasbonStatus.disputed => l10n.kasbonStatusDisputed,
      KasbonStatus.received => l10n.kasbonStatusReceived,
    };
  }

  Future<void> _answer(
    CollectorKasbonItem item, {
    required bool approve,
    required bool partial,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    int? approvedAmount = item.record.requestedAmountRupiah;
    String? reason;

    if (approve && partial) {
      final ctrl = TextEditingController(
        text: item.record.requestedAmountRupiah.toString(),
      );
      approvedAmount = await showDialog<int>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.kasbonApprovePartialButton),
          content: TextField(
            key: const Key('collector_kasbon_partial_field'),
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: l10n.kasbonApproveAmountLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.exportCancelButton),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(
                int.tryParse(ctrl.text.replaceAll(RegExp(r'[^0-9]'), '')),
              ),
              child: Text(l10n.pointsDialogSaveButton),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (approvedAmount == null || approvedAmount <= 0 || !mounted) return;
    } else if (!approve) {
      final ctrl = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.kasbonRejectButton),
          content: TextField(
            key: const Key('collector_kasbon_reject_field'),
            controller: ctrl,
            decoration: InputDecoration(
              labelText: l10n.kasbonRejectReasonLabel,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.exportCancelButton),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: Text(l10n.pointsDialogSaveButton),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (reason == null || reason.isEmpty || !mounted) return;
    }

    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(collectorKasbonRepositoryProvider).answerCollectorKasbon(
            kasbonId: item.record.id,
            approve: approve,
            approvedAmountRupiah: approve ? approvedAmount : null,
            reason: reason,
            actorAccountId: session?.accountId ?? 'collector-local',
          );
      if (widget.args.preloadedItems == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handOver(CollectorKasbonItem item) async {
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(collectorKasbonRepositoryProvider).markHandedOver(
            kasbonId: item.record.id,
            actorAccountId: session?.accountId ?? 'collector-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (widget.args.preloadedItems == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addPhoto(CollectorKasbonItem item, PhotoOrigin origin) async {
    final path = widget.args.onPickPhoto != null
        ? await widget.args.onPickPhoto!(origin)
        : await ref.read(photoCaptureServiceProvider).captureAndQueue(
              table: 'foto_kesepakatan',
              rowId: item.record.id,
              fromCamera: origin == PhotoOrigin.camera,
            );
    if (path == null || path.isEmpty || !mounted) return;

    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref.read(kasbonRepositoryProvider).addAgreementPhoto(
            kasbonId: item.record.id,
            businessId: widget.args.businessId,
            memberId: item.record.memberId,
            photoPath: path,
            origin: origin,
            actorAccountId: session?.accountId ?? 'collector-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (widget.args.preloadedItems == null) await _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('collector_kasbon_requests_screen'),
      appBar: AppBar(title: Text(l10n.collectorKasbonTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _items.isEmpty
                ? Center(
                    child: Text(
                      l10n.collectorKasbonEmpty,
                      key: const Key('collector_kasbon_empty'),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(AppTheme.screenPadding),
                    itemCount: _items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppTheme.cardGap),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final rec = item.record;
                      return Card(
                        key: Key('collector_kasbon_item_${rec.id}'),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                item.memberName,
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                formatRupiah(rec.effectiveAmountRupiah),
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(_statusLabel(l10n, rec.status)),
                              if (rec.purpose != null &&
                                  rec.purpose!.isNotEmpty)
                                Text(rec.purpose!),
                              const SizedBox(height: 8),
                              Text(
                                l10n.collectorKasbonMemberDebtLabel(
                                  formatRupiah(item.currentDebtBalanceRupiah),
                                ),
                              ),
                              if (item.nearestDueDateYmd != null)
                                Text(
                                  l10n.collectorKasbonNearestDueLabel(
                                    item.nearestDueDateYmd!,
                                  ),
                                ),
                              Text(
                                l10n.collectorKasbonMemberSales3mLabel(
                                  formatRupiah(item.receiptTotal3MonthsRupiah),
                                ),
                              ),
                              if (rec.status == KasbonStatus.requested) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: AppTheme.primaryButtonMinHeight,
                                  child: FilledButton(
                                    key: Key('col_kasbon_approve_${rec.id}'),
                                    onPressed: _busy
                                        ? null
                                        : () => _answer(
                                              item,
                                              approve: true,
                                              partial: false,
                                            ),
                                    child: Text(l10n.kasbonApproveButton),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        key: Key(
                                          'col_kasbon_partial_${rec.id}',
                                        ),
                                        onPressed: _busy
                                            ? null
                                            : () => _answer(
                                                  item,
                                                  approve: true,
                                                  partial: true,
                                                ),
                                        child: Text(
                                          l10n.kasbonApprovePartialButton,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        key: Key('col_kasbon_reject_${rec.id}'),
                                        onPressed: _busy
                                            ? null
                                            : () => _answer(
                                                  item,
                                                  approve: false,
                                                  partial: false,
                                                ),
                                        child: Text(l10n.kasbonRejectButton),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (rec.status == KasbonStatus.approved) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: AppTheme.primaryButtonMinHeight,
                                  child: FilledButton(
                                    key: Key('col_kasbon_handover_${rec.id}'),
                                    onPressed:
                                        _busy ? null : () => _handOver(item),
                                    child: Text(
                                      l10n.kasbonMarkHandedOverButton,
                                    ),
                                  ),
                                ),
                              ],
                              const Divider(height: 20),
                              Text(
                                l10n.kasbonKtpReminder,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 4),
                              if (item.photos.isEmpty)
                                Text(l10n.kasbonNoAgreementPhotoNote)
                              else
                                for (final ph in item.photos)
                                  Text(
                                    '${ph.senderDisplayName ?? ph.createdBy} • ${ph.createdAt}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _addPhoto(
                                                item,
                                                PhotoOrigin.camera,
                                              ),
                                      child: Text(
                                        l10n.kasbonAddPhotoCameraButton,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _busy
                                          ? null
                                          : () => _addPhoto(
                                                item,
                                                PhotoOrigin.gallery,
                                              ),
                                      child: Text(
                                        l10n.kasbonAddPhotoGalleryButton,
                                      ),
                                    ),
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

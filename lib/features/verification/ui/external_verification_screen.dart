import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/members/domain/invitation.dart';
import 'package:bukutimbang/features/verification/data/external_verification_repository.dart';
import 'package:bukutimbang/features/verification/domain/external_verification_policy.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ExternalVerificationScreenArgs {
  final String plotId;
  final bool isPlotOwner;
  final List<ExternalReceiptVerificationItem>? preloadedItems;

  const ExternalVerificationScreenArgs({
    required this.plotId,
    required this.isPlotOwner,
    this.preloadedItems,
  });
}

/// Owner screen for UC-29 (`Pembenaran nota oleh pengepul luar`):
/// - Workers (`isPlotOwner == false`) NEVER see links or request controls (K2).
/// - Always displays the external collector phone number being verified.
/// - Shows the disclaimer that the app cannot verify who pressed the web button.
/// - Disables "Minta pembenaran" until owner marks "Sudah saya hubungi".
/// - Opens WhatsApp from the owner's phone with a single-use, 7-day link.
class ExternalVerificationScreen extends ConsumerStatefulWidget {
  final ExternalVerificationScreenArgs args;

  const ExternalVerificationScreen({super.key, required this.args});

  @override
  ConsumerState<ExternalVerificationScreen> createState() =>
      _ExternalVerificationScreenState();
}

class _ExternalVerificationScreenState
    extends ConsumerState<ExternalVerificationScreen> {
  static const ExternalVerificationPolicy _policy =
      ExternalVerificationPolicy();

  List<ExternalReceiptVerificationItem> _items = const [];
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!widget.args.isPlotOwner) {
      _loading = false;
      return;
    }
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
          .read(externalVerificationRepositoryProvider)
          .listExternalReceipts(widget.args.plotId);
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

  Future<void> _markPhoneContacted(ExternalReceiptVerificationItem item) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      await ref
          .read(externalVerificationRepositoryProvider)
          .approveCollectorPhone(
            plotId: widget.args.plotId,
            collectorName: item.collectorName,
            whatsappNumber: item.collectorWhatsapp,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? 'local-hp',
          );
      if (!mounted) return;
      final normalized = normalizeCollectorPhone(item.collectorWhatsapp);
      setState(() {
        _items = _items
            .map(
              (entry) =>
                  normalizeCollectorPhone(entry.collectorWhatsapp) == normalized
                  ? ExternalReceiptVerificationItem(
                      plotReceiptId: entry.plotReceiptId,
                      plotId: entry.plotId,
                      tenancyId: entry.tenancyId,
                      dateYmd: entry.dateYmd,
                      collectorName: entry.collectorName,
                      collectorWhatsapp: entry.collectorWhatsapp,
                      nettoGram: entry.nettoGram,
                      pricePerKg: entry.pricePerKg,
                      totalRupiah: entry.totalRupiah,
                      sourceLabel: entry.sourceLabel,
                      phoneApprovedByOwner: true,
                    )
                  : entry,
            )
            .toList(growable: false);
        _busy = false;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.verifyExtApprovedSuccess)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
    }
  }

  Future<void> _requestVerification(
    ExternalReceiptVerificationItem item,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final session = ref.read(sessionControllerProvider);
    setState(() => _busy = true);
    try {
      final issued = await ref
          .read(externalVerificationRepositoryProvider)
          .prepareVerificationRequest(
            plotId: widget.args.plotId,
            plotReceiptId: item.plotReceiptId,
            collectorPhone: item.collectorWhatsapp,
            actorAccountId: session?.accountId ?? 'owner-local',
            deviceCode: session?.deviceCode ?? '',
          );
      final totalText = item.totalRupiah == null
          ? l10n.gardenPricePendingLabel
          : formatRupiah(item.totalRupiah!);
      final message = l10n.verifyExtWaMessage(
        item.collectorName,
        item.dateYmd,
        formatKg(item.nettoGram),
        totalText,
        issued.verificationUrl,
      );
      await ref.read(whatsappLauncherProvider).openInvite(
            whatsappNumber: item.collectorWhatsapp,
            message: message,
          );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    // K2: Workers NEVER see verification links or request controls.
    if (!widget.args.isPlotOwner) {
      return Scaffold(
        key: const Key('external_verification_worker_blocked_screen'),
        appBar: AppBar(title: Text(l10n.verifyExtScreenTitle)),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: Text(
                l10n.verifyExtWorkerUnavailable,
                key: const Key('verify_ext_worker_unavailable'),
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      key: const Key('external_verification_screen'),
      appBar: AppBar(title: Text(l10n.verifyExtScreenTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  Card(
                    key: const Key('verify_ext_disclaimer_card'),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.verifyExtOwnerDisclaimer,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            l10n.verifyExtLinkValidityNote,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  if (_items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        l10n.verifyExtEmpty,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge,
                      ),
                    )
                  else
                    for (final item in _items) ...[
                      _ExternalReceiptCard(
                        item: item,
                        busy: _busy,
                        canRequest: _policy.canRequestVerification(
                          isPlotOwner: widget.args.isPlotOwner,
                          phoneIsApproved: item.phoneApprovedByOwner,
                          collectorPhone: item.collectorWhatsapp,
                        ),
                        onMarkContacted: () => _markPhoneContacted(item),
                        onRequestVerification: () => _requestVerification(item),
                      ),
                      const SizedBox(height: AppTheme.cardGap),
                    ],
                ],
              ),
      ),
    );
  }
}

class _ExternalReceiptCard extends StatelessWidget {
  final ExternalReceiptVerificationItem item;
  final bool busy;
  final bool canRequest;
  final VoidCallback onMarkContacted;
  final VoidCallback onRequestVerification;

  const _ExternalReceiptCard({
    required this.item,
    required this.busy,
    required this.canRequest,
    required this.onMarkContacted,
    required this.onRequestVerification,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final hasPhone = normalizeCollectorPhone(item.collectorWhatsapp).isNotEmpty;
    final statusText = item.isConfirmedByCollector
        ? l10n.verifyExtLabelConfirmed
        : l10n.verifyExtLabelSelfRecorded;

    return Card(
      key: Key('verify_ext_card_${item.plotReceiptId}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.collectorName,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                Chip(
                  key: Key('verify_ext_label_${item.plotReceiptId}'),
                  label: Text(statusText),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${formatDateForPeople(item.dateYmd)} • ${formatKg(item.nettoGram)} • '
              '${item.totalRupiah == null ? l10n.gardenPricePendingLabel : formatRupiah(item.totalRupiah!)}',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 6),
            Text(
              hasPhone
                  ? l10n.verifyExtCollectorPhoneLabel(item.collectorWhatsapp)
                  : l10n.verifyExtNoPhoneLabel,
              key: Key('verify_ext_phone_${item.plotReceiptId}'),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            if (item.phoneApprovedByOwner)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    const Icon(Icons.verified_outlined, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.verifyExtContactedBadge,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              )
            else if (hasPhone) ...[
              Text(
                l10n.verifyExtMustContactHint,
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: AppTheme.primaryButtonMinHeight,
                child: OutlinedButton.icon(
                  key: Key('verify_ext_mark_contacted_${item.plotReceiptId}'),
                  onPressed: busy ? null : onMarkContacted,
                  icon: const Icon(Icons.phone_in_talk_outlined),
                  label: Text(l10n.verifyExtMarkContactedButton),
                ),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              height: AppTheme.primaryButtonMinHeight,
              child: FilledButton.icon(
                key: Key('verify_ext_request_${item.plotReceiptId}'),
                onPressed: (!busy && canRequest) ? onRequestVerification : null,
                icon: const Icon(Icons.send_outlined),
                label: Text(l10n.verifyExtRequestButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

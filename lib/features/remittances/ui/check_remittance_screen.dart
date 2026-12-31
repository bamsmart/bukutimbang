import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/photo/evidence_photo.dart';
import 'package:bukutimbang/core/time/date_display.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/remittances/data/remittance_check_query.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Local calendar date of a stored UTC timestamp.
String _dayOf(String isoUtc) {
  final local = DateTime.parse(isoUtc).toLocal();
  return formatDateForPeople(local.toIso8601String().substring(0, 10));
}

/// The owner checks one incoming remittance and confirms or questions it
/// (`UC-18`, steps 3 to 5). The worker sees the same page without the owner's
/// buttons and may cancel a remittance that is not confirmed yet.
class CheckRemittanceScreen extends ConsumerStatefulWidget {
  final String remittanceId;

  const CheckRemittanceScreen({super.key, required this.remittanceId});

  @override
  ConsumerState<CheckRemittanceScreen> createState() =>
      _CheckRemittanceScreenState();
}

class _CheckRemittanceScreenState extends ConsumerState<CheckRemittanceScreen> {
  RemittanceCheck? _check;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final check = await loadRemittanceCheck(
      ref.read(databaseProvider),
      widget.remittanceId,
    );
    if (!mounted) return;
    setState(() {
      _check = check;
      _loading = false;
    });
  }

  Future<void> _run(Future<void> Function(RemittanceRepository repo) act) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await act(ref.read(remittanceRepositoryProvider));
      ref.invalidate(remittancesToCheckProvider);
      await _load();
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _error = AppLocalizations.of(context)!.checkRemitFailed,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _askReason(String title, String hint) =>
      showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _ReasonSheet(title: title, hint: hint),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final check = _check;
    return Scaffold(
      key: const Key('check_remittance_screen'),
      appBar: AppBar(title: Text(l10n.checkRemitTitle)),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : check == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppTheme.screenPadding),
                  child: Text(
                    l10n.checkRemitNotFound,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : _body(l10n, check),
      ),
    );
  }

  Widget _body(AppLocalizations l10n, RemittanceCheck check) {
    final session = ref.watch(sessionControllerProvider);
    final theme = Theme.of(context);
    final remittance = check.remittance;
    final isOwner = session?.accountId == check.ownerAccountId;
    final proof = remittance.proofPath?.trim() ?? '';
    final status = remittance.status;
    final open =
        status == RemittanceStatus.sent || status == RemittanceStatus.disputed;
    final transfer = remittance.method == RemittanceMethod.transfer;
    final accountId = session?.accountId ?? '';
    final deviceCode = session?.deviceCode ?? '';

    return ListView(
      padding: const EdgeInsets.all(AppTheme.screenPadding),
      children: [
        Text(
          formatRupiah(remittance.amountRupiah),
          key: const Key('check_remittance_amount'),
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.checkRemitFrom(check.workerName, check.plotName),
          style: theme.textTheme.titleMedium,
        ),
        Text(
          transfer
              ? l10n.checkRemitSentTransfer(_dayOf(remittance.createdAt))
              : l10n.checkRemitSentCash(_dayOf(remittance.createdAt)),
        ),
        if (remittance.forLoanRupiah > 0)
          Text(
            l10n.checkRemitLoanPart(formatRupiah(remittance.forLoanRupiah)),
          ),
        // The question below already says what a fresh remittance waits for.
        if (!isOwner || status != RemittanceStatus.sent) ...[
          const SizedBox(height: 12),
          _StatusLine(status: status, l10n: l10n),
        ],
        if (check.sales.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(l10n.checkRemitSalesTitle, style: theme.textTheme.titleMedium),
          for (final sale in check.sales)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(child: Text(formatDateForPeople(sale.saleDateYmd))),
                  Text(formatRupiah(sale.amountRupiah)),
                ],
              ),
            ),
        ],
        const SizedBox(height: 16),
        if (proof.isEmpty)
          Text(l10n.checkRemitNoProof)
        else
          EvidencePhoto(path: proof, label: l10n.checkRemitProofLabel),
        if (remittance.note?.trim().isNotEmpty ?? false) ...[
          const SizedBox(height: 12),
          Text(remittance.note!.trim()),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ],
        if (isOwner && open) ...[
          const SizedBox(height: 20),
          Text(
            transfer ? l10n.checkRemitBankReminder : l10n.checkRemitCashReminder,
            key: const Key('check_remittance_reminder'),
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 58,
            child: FilledButton.icon(
              key: const Key('check_remittance_received'),
              onPressed: _busy
                  ? null
                  : () => _run(
                      (repo) => repo.confirmRemittanceReceived(
                        remittanceId: remittance.id,
                        actorAccountId: accountId,
                        deviceCode: deviceCode,
                      ),
                    ),
              icon: const Icon(Icons.check_circle_outline),
              label: Text(l10n.inspectConfirmReceivedButton),
            ),
          ),
          if (status == RemittanceStatus.sent) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 58,
              child: OutlinedButton.icon(
                key: const Key('check_remittance_question'),
                onPressed: _busy
                    ? null
                    : () async {
                        final statement = await _askReason(
                          l10n.checkRemitQuestionTitle,
                          l10n.checkRemitQuestionHint,
                        );
                        if (statement == null) return;
                        await _run(
                          (repo) => repo.disputeRemittance(
                            remittanceId: remittance.id,
                            actorAccountId: accountId,
                            ownerStatement: statement,
                          ),
                        );
                      },
                icon: const Icon(Icons.help_outline),
                label: Text(l10n.checkRemitQuestionButton),
              ),
            ),
          ],
        ],
        if (isOwner && status == RemittanceStatus.received) ...[
          const SizedBox(height: 20),
          SizedBox(
            height: 58,
            child: OutlinedButton.icon(
              key: const Key('check_remittance_undo'),
              onPressed: _busy
                  ? null
                  : () async {
                      final reason = await _askReason(
                        l10n.inspectUndoConfirmButton,
                        l10n.inspectUndoReasonLabel,
                      );
                      if (reason == null) return;
                      await _run(
                        (repo) => repo.undoRemittanceConfirmation(
                          remittanceId: remittance.id,
                          actorAccountId: accountId,
                          deviceCode: deviceCode,
                          reason: reason,
                        ),
                      );
                    },
              icon: const Icon(Icons.undo),
              label: Text(l10n.inspectUndoConfirmButton),
            ),
          ),
        ],
        if (!isOwner && status == RemittanceStatus.sent) ...[
          const SizedBox(height: 20),
          Text(l10n.checkRemitCancelExplain),
          const SizedBox(height: 12),
          SizedBox(
            height: 58,
            child: OutlinedButton.icon(
              key: const Key('check_remittance_cancel'),
              onPressed: _busy
                  ? null
                  : () => _run(
                      (repo) => repo.cancelSentRemittanceByWorker(
                        remittanceId: remittance.id,
                        actorAccountId: accountId,
                      ),
                    ),
              icon: const Icon(Icons.close),
              label: Text(l10n.checkRemitCancelButton),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  final RemittanceStatus status;
  final AppLocalizations l10n;

  const _StatusLine({required this.status, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final (icon, text) = switch (status) {
      RemittanceStatus.sent => (Icons.schedule, l10n.checkRemitStatusSent),
      RemittanceStatus.received => (
        Icons.check_circle,
        l10n.checkRemitStatusReceived,
      ),
      RemittanceStatus.disputed => (
        Icons.help_outline,
        l10n.checkRemitStatusDisputed,
      ),
      RemittanceStatus.cancelled => (
        Icons.cancel_outlined,
        l10n.checkRemitStatusCancelled,
      ),
    };
    return Row(
      key: const Key('check_remittance_status'),
      children: [
        Icon(icon),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    );
  }
}

class _ReasonSheet extends StatefulWidget {
  final String title;
  final String hint;

  const _ReasonSheet({required this.title, required this.hint});

  @override
  State<_ReasonSheet> createState() => _ReasonSheetState();
}

class _ReasonSheetState extends State<_ReasonSheet> {
  final _reason = TextEditingController();
  bool _missing = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final reason = _reason.text.trim();
    if (reason.isEmpty) {
      setState(() => _missing = true);
    } else {
      Navigator.of(context).pop(reason);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              key: const Key('check_remittance_reason_field'),
              controller: _reason,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: widget.hint,
                errorText: _missing ? l10n.checkRemitReasonMissing : null,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 58,
              child: FilledButton(
                key: const Key('check_remittance_reason_save'),
                onPressed: _save,
                child: Text(l10n.checkRemitReasonSave),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final remittancesToCheckProvider = FutureProvider<List<RemittanceCheck>>((
  ref,
) async {
  final session = ref.watch(sessionControllerProvider);
  if (session == null) return const [];
  return ref.watch(remittancesToCheckLoaderProvider)(session.accountId);
});

/// "Money to check" entry for the owner's home and plot page. Takes no space
/// when there is nothing to check. Opens the remittance directly when there is
/// one, or a short list when there are more.
class RemittancesToCheckCard extends ConsumerWidget {
  final String? plotId;

  const RemittancesToCheckCard({super.key, this.plotId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final all = ref.watch(remittancesToCheckProvider).value ?? const [];
    final items = [
      for (final check in all)
        if (plotId == null || check.remittance.plotId == plotId) check,
    ];
    if (items.isEmpty) return const SizedBox.shrink();

    Future<void> open(RemittanceCheck check) async {
      await context.push(checkRemittancePath(check.remittance.id));
      ref.invalidate(remittancesToCheckProvider);
    }

    final total = items.fold<int>(
      0,
      (sum, check) => sum + check.remittance.amountRupiah,
    );
    return Padding(
      padding: const EdgeInsets.only(top: AppTheme.cardGap),
      child: Card(
        key: const Key('remittances_to_check_card'),
        margin: EdgeInsets.zero,
        child: ListTile(
          minTileHeight: 64,
          leading: const Icon(Icons.payments_outlined),
          title: Text(l10n.checkRemitCardTitle(formatRupiah(total))),
          subtitle: Text(
            items.length == 1
                ? l10n.checkRemitFrom(
                    items.single.workerName,
                    items.single.plotName,
                  )
                : l10n.checkRemitCardCount(items.length),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () async {
            if (items.length == 1) return open(items.single);
            final chosen = await showModalBottomSheet<RemittanceCheck>(
              context: context,
              isScrollControlled: true,
              builder: (sheet) => SafeArea(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(sheet).height * 0.8,
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final check in items)
                        ListTile(
                          key: Key('remittance_to_check_${check.remittance.id}'),
                          minTileHeight: 64,
                          title: Text(
                            formatRupiah(check.remittance.amountRupiah),
                          ),
                          subtitle: Text(
                            '${l10n.checkRemitFrom(check.workerName, check.plotName)}\n${_dayOf(check.remittance.createdAt)}',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(sheet).pop(check),
                        ),
                    ],
                  ),
                ),
              ),
            );
            if (chosen != null) await open(chosen);
          },
        ),
      ),
    );
  }
}

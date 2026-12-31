import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/weighing/data/weighing_repository.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:bukutimbang/features/weighing/ui/weighing_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Navigation arguments for [WeighingSessionScreen].
class WeighingSessionArgs {
  final WeighingSession session;
  final String locationName;

  const WeighingSessionArgs({
    required this.session,
    required this.locationName,
  });
}

/// One open weighing session: pick who is selling, continue or discard
/// unfinished drafts, and close the session (`UC-08`).
class WeighingSessionScreen extends ConsumerStatefulWidget {
  final WeighingSessionArgs args;

  const WeighingSessionScreen({super.key, required this.args});

  @override
  ConsumerState<WeighingSessionScreen> createState() =>
      _WeighingSessionScreenState();
}

class _WeighingSessionScreenState extends ConsumerState<WeighingSessionScreen> {
  final _searchController = TextEditingController();
  List<Member> _members = const [];
  List<Receipt> _drafts = const [];
  Map<String, String> _nameById = const {};
  bool _loading = true;
  bool _busy = false;

  WeighingSession get _session => widget.args.session;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final memberRepo = ref.read(memberRepositoryProvider);
    final everyone = await memberRepo.listMembers(
      businessId: _session.businessId,
    );
    final drafts = await ref
        .read(weighingRepositoryProvider)
        .listDraftReceipts(sessionId: _session.id);
    if (!mounted) return;
    setState(() {
      _nameById = {for (final m in everyone) m.id: m.name};
      _drafts = drafts;
      _loading = false;
    });
    await _search();
  }

  Future<void> _search() async {
    final query = _searchController.text;
    final found = await ref
        .read(memberRepositoryProvider)
        .listMembers(
          businessId: _session.businessId,
          activeOnly: true,
          query: query,
        );
    if (!mounted || query != _searchController.text) return;
    setState(() => _members = found);
  }

  Future<void> _addMember() async {
    await context.push<bool>(addMemberRoute, extra: _session.businessId);
    if (mounted) await _load();
  }

  Future<void> _openWeighing(String memberId, {String? draftId}) async {
    await context.push(
      weighingRoute,
      extra: WeighingScreenArgs(
        businessId: _session.businessId,
        sessionId: _session.id,
        locationId: _session.locationId,
        sessionDateYmd: _session.dateYmd,
        memberId: memberId,
        memberName: _nameById[memberId] ?? '',
        existingDraftReceiptId: draftId,
      ),
    );
    if (mounted) await _load();
  }

  /// K3: a member with an unfinished draft continues it or throws it away,
  /// never silently starts a second one.
  Future<void> _pickMember(Member member) async {
    final draft = _drafts.where((d) => d.memberId == member.id).firstOrNull;
    if (draft == null) return _openWeighing(member.id);

    final l10n = AppLocalizations.of(context)!;
    final resume = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.weighingResumeDraftTitle),
        content: Text(
          l10n.weighingResumeDraftBody(formatKg(draft.totalNettoGram)),
        ),
        actions: [
          TextButton(
            key: const Key('resume_draft_discard'),
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.weighingDiscardDraftButton),
          ),
          FilledButton(
            key: const Key('resume_draft_continue'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.weighingResumeDraftButton),
          ),
        ],
      ),
    );
    if (resume == null || !mounted) return;
    if (resume) return _openWeighing(member.id, draftId: draft.id);
    if (await _discard(draft) && mounted) await _openWeighing(member.id);
  }

  Future<bool> _discard(Receipt draft) async {
    final l10n = AppLocalizations.of(context)!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.weighingDiscardDraftButton),
        content: Text(l10n.weighingDiscardDraftBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.actionCancel),
          ),
          FilledButton(
            key: const Key('discard_draft_confirm'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.weighingDiscardDraftButton),
          ),
        ],
      ),
    );
    if (sure != true) return false;
    await ref.read(weighingRepositoryProvider).deleteDraftReceipt(draft.id);
    await _load();
    return true;
  }

  Future<void> _close() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(weighingRepositoryProvider).closeSession(_session.id);
      if (mounted) Navigator.of(context).pop();
    } on SessionHasDraftsException {
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.weighingCloseSessionHasDrafts,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      key: const Key('weighing_session_screen'),
      appBar: AppBar(
        title: Text(l10n.weighingPickMemberTitle),
        actions: [
          IconButton(
            key: const Key('session_add_member_button'),
            tooltip: l10n.addMemberTitle,
            icon: const Icon(Icons.person_add_alt_1_outlined),
            onPressed: _addMember,
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(AppTheme.screenPadding),
                children: [
                  Text(
                    '${widget.args.locationName} • ${_session.dateYmd}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppTheme.cardGap),
                  if (_drafts.isNotEmpty) ...[
                    Text(
                      l10n.weighingDraftsSectionTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final d in _drafts)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          key: Key('draft_${d.id}'),
                          title: Text(_nameById[d.memberId] ?? ''),
                          subtitle: Text(formatKg(d.totalNettoGram)),
                          trailing: IconButton(
                            key: Key('discard_draft_${d.id}'),
                            tooltip: l10n.weighingDiscardDraftButton,
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _discard(d),
                          ),
                          onTap: () => _openWeighing(d.memberId, draftId: d.id),
                        ),
                      ),
                    const SizedBox(height: AppTheme.cardGap),
                  ],
                  TextField(
                    key: const Key('session_member_search'),
                    controller: _searchController,
                    onChanged: (_) => _search(),
                    decoration: InputDecoration(
                      hintText: l10n.membersSearchHint,
                      prefixIcon: const Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_members.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        l10n.membersEmpty,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  for (final m in _members)
                    ListTile(
                      key: Key('session_member_${m.id}'),
                      minTileHeight: 56,
                      title: Text(m.name),
                      subtitle: m.nickname == null ? null : Text(m.nickname!),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _pickMember(m),
                    ),
                ],
              ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: OutlinedButton(
            key: const Key('close_session_button'),
            onPressed: _busy ? null : _close,
            child: Text(l10n.weighingCloseSessionButton),
          ),
        ),
      ),
    );
  }
}

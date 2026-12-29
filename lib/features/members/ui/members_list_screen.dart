import 'package:bukutimbang/app/router.dart';
import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/debts/ui/collector_kasbon_requests_screen.dart';
import 'package:bukutimbang/features/members/data/member_repository.dart';
import 'package:bukutimbang/features/members/domain/member_models.dart';
import 'package:bukutimbang/features/members/ui/member_detail_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Displays all members of a collector business with search (name, nickname,
/// last 4 digits of WA) and navigation to add or view member details.
class MembersListScreen extends ConsumerStatefulWidget {
  final String businessId;

  const MembersListScreen({
    super.key,
    required this.businessId,
  });

  @override
  ConsumerState<MembersListScreen> createState() => _MembersListScreenState();
}

class _MembersListScreenState extends ConsumerState<MembersListScreen> {
  final _searchController = TextEditingController();
  List<Member> _members = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    final repo = ref.read(memberRepositoryProvider);
    final items = await repo.listMembers(
      businessId: widget.businessId,
      query: _searchController.text,
    );
    if (!mounted) return;
    setState(() {
      _members = items;
      _loading = false;
    });
  }

  Future<void> _openAddMember() async {
    final added = await context.push<bool>(
      addMemberRoute,
      extra: widget.businessId,
    );
    if (added == true) {
      await _loadMembers();
    }
  }

  Future<void> _openMemberDetail(Member member) async {
    final changed = await context.push<bool>(
      memberDetailRoute,
      extra: MemberDetailArgs(
        businessId: widget.businessId,
        memberId: member.id,
      ),
    );
    if (changed == true) {
      await _loadMembers();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final hasQuery = _searchController.text.trim().isNotEmpty;

    return Scaffold(
      key: const Key('members_list_screen'),
      appBar: AppBar(
        title: Text(l10n.membersTitle),
        actions: [
          IconButton(
            key: const Key('open_member_activity_button'),
            tooltip: l10n.activityScreenTitle,
            icon: const Icon(Icons.event_available_outlined),
            onPressed: () => context.push(
              memberActivityRoute,
              extra: widget.businessId,
            ),
          ),
          IconButton(
            key: const Key('open_collector_kasbon_button'),
            tooltip: l10n.collectorKasbonTitle,
            icon: const Icon(Icons.request_quote_outlined),
            onPressed: () => context.push(
              collectorKasbonRoute,
              extra: CollectorKasbonRequestsArgs(businessId: widget.businessId),
            ),
          ),
          IconButton(
            key: const Key('open_due_debts_button'),
            tooltip: l10n.dueDebtsScreenTitle,
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () => context.push(
              dueDebtsRoute,
              extra: widget.businessId,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPadding,
                AppTheme.screenPadding,
                AppTheme.screenPadding,
                AppTheme.cardGap,
              ),
              child: TextField(
                key: const Key('members_search_field'),
                controller: _searchController,
                onChanged: (_) => _loadMembers(),
                decoration: InputDecoration(
                  hintText: l10n.membersSearchHint,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: hasQuery
                      ? IconButton(
                          key: const Key('members_search_clear_button'),
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            _loadMembers();
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppTheme.surfaceColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppTheme.borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: AppTheme.borderColor),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _members.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              hasQuery
                                  ? l10n.membersSearchEmpty
                                  : l10n.membersEmpty,
                              key: const Key('members_empty_state'),
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: AppTheme.secondaryTextColor,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(
                            AppTheme.screenPadding,
                            0,
                            AppTheme.screenPadding,
                            AppTheme.screenPadding,
                          ),
                          itemCount: _members.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppTheme.cardGap),
                          itemBuilder: (context, index) {
                            final member = _members[index];
                            return _MemberTile(
                              member: member,
                              onTap: () => _openMemberDetail(member),
                            );
                          },
                        ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: FilledButton.icon(
                key: const Key('add_member_button'),
                onPressed: _openAddMember,
                icon: const Icon(Icons.person_add_alt_1),
                label: Text(l10n.membersAddButton),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  final Member member;
  final VoidCallback onTap;

  const _MemberTile({
    required this.member,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final disambiguation = member.disambiguationParts;
    final subtitleText = disambiguation.isNotEmpty
        ? disambiguation.join(' • ')
        : l10n.membersNoWhatsapp;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        key: Key('member_tile_${member.id}'),
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.name,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitleText,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MemberStatusBadge(member: member),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared status pill displaying both icon/color and text (never color alone).
class MemberStatusBadge extends StatelessWidget {
  final Member member;

  const MemberStatusBadge({super.key, required this.member});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (!member.isActive) {
      return _BadgePill(
        label: l10n.memberStatusInactive,
        backgroundColor: AppTheme.errorBackgroundColor,
        foregroundColor: AppTheme.errorColor,
      );
    }

    return switch (member.invitationStatus) {
      InvitationStatus.active => _BadgePill(
          label: l10n.memberStatusActive,
          backgroundColor: AppTheme.lightGreenSurfaceColor,
          foregroundColor: AppTheme.primaryColor,
          icon: Icons.check_circle,
        ),
      InvitationStatus.invited => _BadgePill(
          label: l10n.memberStatusInvited,
          backgroundColor: AppTheme.warningBackgroundColor,
          foregroundColor: AppTheme.warningTextColor,
        ),
      InvitationStatus.notInvited => _BadgePill(
          label: l10n.memberStatusNotInvited,
          backgroundColor: AppTheme.backgroundColor,
          foregroundColor: AppTheme.secondaryTextColor,
        ),
    };
  }
}

class _BadgePill extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;

  const _BadgePill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: foregroundColor,
            ),
          ),
        ],
      ),
    );
  }
}

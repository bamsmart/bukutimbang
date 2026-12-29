import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/notifications/data/notification_repository.dart';
import 'package:bukutimbang/features/notifications/domain/notification_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// In-app notification inbox (`UC-20-T4`).
/// Works fully offline and even when OS push permission is denied.
class NotificationsScreen extends ConsumerStatefulWidget {
  final List<NotificationItem>? preloadedItems;
  final void Function(String route)? onNavigateRoute;

  const NotificationsScreen({
    super.key,
    this.preloadedItems,
    this.onNavigateRoute,
  });

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<NotificationItem> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    if (widget.preloadedItems != null) {
      _items = widget.preloadedItems!;
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final list = await ref
          .read(notificationRepositoryProvider)
          .listForAccount(session.accountId);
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

  Future<void> _onTapItem(NotificationItem item) async {
    if (widget.preloadedItems == null && item.isUnread) {
      await ref.read(notificationRepositoryProvider).markAsRead(item.id);
    }
    final targetRoute = resolveNotificationRoute(item);
    if (!mounted) return;
    if (widget.onNavigateRoute != null) {
      widget.onNavigateRoute!(targetRoute);
      return;
    }
    context.push(targetRoute);
  }

  Future<void> _markAllRead() async {
    final session = ref.read(sessionControllerProvider);
    if (session == null) return;
    await ref
        .read(notificationRepositoryProvider)
        .markAllAsRead(session.accountId);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      key: const Key('notifications_screen'),
      appBar: AppBar(
        title: Text(l10n.notifScreenTitle),
        actions: [
          if (_items.any((i) => i.isUnread))
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
              ),
              onPressed: _markAllRead,
              child: Text(l10n.notifMarkAllReadButton),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.notifications_none, size: 48),
                    const SizedBox(height: 12),
                    Text(
                      l10n.notifEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.notifEmptyBody,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = _items[index];
                return Card(
                  key: Key('notif_item_${item.id}'),
                  child: ListTile(
                    leading: Icon(
                      item.isUnread
                          ? Icons.mark_chat_unread
                          : Icons.notifications_outlined,
                    ),
                    title: Text(item.title),
                    subtitle: Text(item.body),
                    trailing: item.isUnread
                        ? Chip(label: Text(l10n.notifUnreadBadge))
                        : null,
                    onTap: () => _onTapItem(item),
                  ),
                );
              },
            ),
    );
  }
}

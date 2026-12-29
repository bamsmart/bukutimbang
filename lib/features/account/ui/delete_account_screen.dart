import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Account deletion screen requiring the user to type exact `HAPUS` and an
/// active internet connection (`UC-03-T3`).
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _confirmationController = TextEditingController();
  AccountDeletionSummary _summary = const AccountDeletionSummary();
  String? _errorMessage;
  bool _submitting = false;

  bool get _isKeywordValid => _confirmationController.text.trim() == 'HAPUS';

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  @override
  void dispose() {
    _confirmationController.dispose();
    super.dispose();
  }

  Future<void> _loadSummary() async {
    final summary = await ref
        .read(sessionControllerProvider.notifier)
        .loadDeletionSummary();
    if (!mounted) return;
    setState(() => _summary = summary);
  }

  Future<void> _handleDelete() async {
    if (!_isKeywordValid || _submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final isOnline = ref.read(isOnlineProvider);

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });

    final result = await ref
        .read(sessionControllerProvider.notifier)
        .deleteAccount(isOnline: isOnline);

    if (!mounted) return;
    setState(() {
      _submitting = false;
      switch (result) {
        case AccountDeletionSuccess():
          _errorMessage = null;
        case AccountDeletionOfflineRejected():
          _errorMessage = l10n.deleteAccountOfflineError;
        case AccountDeletionFailure(:final message):
          _errorMessage = message;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.deleteAccountTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.deleteAccountWhatRemovedTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.deleteAccountWhatRemovedBody,
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        l10n.deleteAccountWhatKeptTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.deleteAccountWhatKeptBody,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
              if (_summary.hasActiveObligations) ...[
                const SizedBox(height: AppTheme.cardGap),
                Container(
                  key: const Key('delete_obligations_warning'),
                  decoration: BoxDecoration(
                    color: AppTheme.warningBackgroundColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    l10n.deleteAccountObligationsWarning(
                      _summary.activeTenancyCount,
                      _summary.activeDebtCount,
                    ),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.warningTextColor,
                    ),
                  ),
                ),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: AppTheme.cardGap),
                Container(
                  key: const Key('delete_account_error'),
                  decoration: BoxDecoration(
                    color: AppTheme.errorBackgroundColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.errorColor,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                l10n.deleteAccountTypePrompt,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('delete_account_keyword_field'),
                controller: _confirmationController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: l10n.deleteAccountInputHint,
                  filled: true,
                  fillColor: AppTheme.surfaceColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('delete_account_confirm_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.errorColor,
                  foregroundColor: AppTheme.onErrorColor,
                ),
                onPressed: _isKeywordValid && !_submitting
                    ? _handleDelete
                    : null,
                child: Text(l10n.deleteAccountConfirmButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

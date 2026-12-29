import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _isLoading = false;
  AuthSignInResult? _lastError;

  Future<void> _handleSignIn() async {
    setState(() {
      _isLoading = true;
      _lastError = null;
    });

    final result = await ref
        .read(sessionControllerProvider.notifier)
        .signInWithGoogle();

    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _lastError = result is AuthSignInSuccess ? null : result;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final session = ref.watch(sessionControllerProvider);

    final errorMessage = switch (_lastError) {
      AuthSignInCancelled() => l10n.signInCancelledMessage,
      AuthSignInFailure() => l10n.signInFailedMessage,
      _ => null,
    };

    return Scaffold(
      backgroundColor: AppTheme.darkGreenColor,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppTheme.screenPadding),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - AppTheme.screenPadding * 2,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 16, left: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.scale_outlined,
                            color: AppTheme.highlightAccentColor,
                            size: 28,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            l10n.appName,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.onPrimaryColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Container(
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceColor,
                        borderRadius: BorderRadius.circular(
                          AppTheme.numberCardRadius,
                        ),
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.signInTitle,
                            style: theme.textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            l10n.signInSubtitle,
                            style: theme.textTheme.bodyMedium,
                          ),
                          if (session?.isDeviceRevoked ?? false) ...[
                            const SizedBox(height: 16),
                            Container(
                              decoration: BoxDecoration(
                                color: AppTheme.errorBackgroundColor,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                l10n.devicesRevokedNotice,
                                key: const Key('device_revoked_banner'),
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: AppTheme.errorColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          if (errorMessage != null) ...[
                            const SizedBox(height: 16),
                            Container(
                              decoration: BoxDecoration(
                                color: AppTheme.errorBackgroundColor,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                errorMessage,
                                key: const Key('sign_in_error_message'),
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  color: AppTheme.errorColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          FilledButton(
                            key: const Key('sign_in_google_button'),
                            onPressed: _isLoading ? null : _handleSignIn,
                            child: _isLoading
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                    ),
                                  )
                                : Text(
                                    errorMessage != null
                                        ? l10n.signInRetryButton
                                        : l10n.signInWithGoogleButton,
                                    textAlign: TextAlign.center,
                                  ),
                          ),
                        ],
                      ),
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

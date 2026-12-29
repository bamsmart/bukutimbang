import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Data usage consent screen shown after sign-in and whenever the consent
/// policy version changes (`UC-03-T1`, K1).
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _declined = false;

  Future<void> _handleAgree() async {
    final version = ref.read(requiredConsentVersionProvider);
    await ref
        .read(sessionControllerProvider.notifier)
        .acceptConsent(version: version);
  }

  Future<void> _handleSignOut() async {
    await ref.read(sessionControllerProvider.notifier).signOut(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.consentTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.consentTitle, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(l10n.consentIntro, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _ConsentBullet(
                        icon: Icons.person_outline,
                        text: l10n.consentItemNamePhone,
                      ),
                      const SizedBox(height: 12),
                      _ConsentBullet(
                        icon: Icons.photo_camera_outlined,
                        text: l10n.consentItemPhoto,
                      ),
                      const SizedBox(height: 12),
                      _ConsentBullet(
                        icon: Icons.location_on_outlined,
                        text: l10n.consentItemLocation,
                      ),
                      const SizedBox(height: 12),
                      _ConsentBullet(
                        icon: Icons.contacts_outlined,
                        text: l10n.consentItemContact,
                      ),
                    ],
                  ),
                ),
              ),
              if (_declined) ...[
                const SizedBox(height: 16),
                Container(
                  key: const Key('consent_declined_banner'),
                  decoration: BoxDecoration(
                    color: AppTheme.errorBackgroundColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.consentDeclinedNotice,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.errorColor,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        key: const Key('consent_sign_out_button'),
                        onPressed: _handleSignOut,
                        child: Text(l10n.profileSignOutButton),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('consent_agree_button'),
                onPressed: _handleAgree,
                child: Text(l10n.consentAgreeButton),
              ),
              const SizedBox(height: AppTheme.cardGap),
              OutlinedButton(
                key: const Key('consent_decline_button'),
                onPressed: () => setState(() => _declined = true),
                child: Text(l10n.consentDeclineButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsentBullet extends StatelessWidget {
  final IconData icon;
  final String text;

  const _ConsentBullet({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppTheme.lightGreenSurfaceColor,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppTheme.primaryColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    );
  }
}

import 'package:bukutimbang/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Main button that stays at the bottom, with at most one lighter button.
class AppBottomButtons extends StatelessWidget {
  const AppBottomButtons({
    super.key,
    required this.primaryKey,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryKey,
    this.secondaryLabel,
    this.onSecondary,
  });

  final Key primaryKey;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final Key? secondaryKey;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPadding,
        8,
        AppTheme.screenPadding,
        AppTheme.screenPadding,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (secondaryLabel != null) ...[
            OutlinedButton(
              key: secondaryKey,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              onPressed: onSecondary,
              child: Text(secondaryLabel!, textAlign: TextAlign.center),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton(
            key: primaryKey,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(
                AppTheme.primaryButtonMinHeight,
              ),
            ),
            onPressed: onPrimary,
            child: Text(primaryLabel, textAlign: TextAlign.center),
          ),
        ],
      ),
    ),
  );
}

/// White card for one item of a list.
class AppListCard extends StatelessWidget {
  const AppListCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: AppTheme.cardGap),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

/// Row that opens another screen.
class AppLinkRow extends StatelessWidget {
  const AppLinkRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: AppTheme.cardGap),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      minTileHeight: 60,
      leading: Icon(icon, color: AppTheme.primaryColor),
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

class AppSectionTitle extends StatelessWidget {
  const AppSectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// A question that still needs an explanation. Never worded as a verdict.
class AppQuestionNote extends StatelessWidget {
  const AppQuestionNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppTheme.warningBackgroundColor,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(text, style: const TextStyle(color: AppTheme.warningTextColor)),
  );
}

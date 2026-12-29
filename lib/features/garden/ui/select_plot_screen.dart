import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Plot picker required before harvesting/selling when a worker has > 1 active
/// plot (`UC-17-T1`, K4). Offers the nearest plot when location is available,
/// but NEVER auto-advances — the worker must tap a plot explicitly.
class SelectPlotScreen extends StatelessWidget {
  final List<WorkerTenancyOverview> activeTenancies;
  final double? currentLat;
  final double? currentLng;

  const SelectPlotScreen({
    super.key,
    required this.activeTenancies,
    this.currentLat,
    this.currentLng,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final nearestId = suggestNearestPlotId(
      currentLat: currentLat,
      currentLng: currentLng,
      plots: activeTenancies.map((t) => t.plot).toList(growable: false),
    );

    return Scaffold(
      key: const Key('select_plot_screen'),
      appBar: AppBar(title: Text(l10n.gardenSelectPlotTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.gardenSelectPlotHint,
                style: theme.textTheme.bodyLarge,
              ),
              const SizedBox(height: AppTheme.cardGap),
              Expanded(
                child: ListView.separated(
                  itemCount: activeTenancies.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppTheme.cardGap),
                  itemBuilder: (context, index) {
                    final item = activeTenancies[index];
                    final isNearest =
                        nearestId != null && item.plot.id == nearestId;
                    return Card(
                      key: Key('select_plot_item_${item.plot.id}'),
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        minVerticalPadding: 14,
                        onTap: () => Navigator.of(context).pop(item),
                        title: Text(
                          item.plot.name,
                          style: theme.textTheme.titleMedium,
                        ),
                        subtitle: Text(formatM2AsHectares(item.plot.areaM2)),
                        trailing: isNearest
                            ? Chip(
                                key: Key('nearest_plot_badge_${item.plot.id}'),
                                label: Text(l10n.gardenNearestPlotBadge),
                              )
                            : const Icon(Icons.chevron_right),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

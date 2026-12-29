import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/collector_reports/domain/report_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Displays TWO separate monthly charts (`UC-14-T3`):
/// 1. Monthly net weight (kg) bar chart.
/// 2. Monthly weighted average price (Rp/kg) line chart that leaves empty
///    months blank and never connects lines across gaps.
class CollectorChartsSection extends StatelessWidget {
  final List<MonthlyChartPoint> points;

  const CollectorChartsSection({
    super.key,
    required this.points,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final hasAnyData = points.any((p) => p.hasData);

    if (!hasAnyData) {
      return Card(
        key: const Key('charts_empty_state'),
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            l10n.reportsChartNoData,
            style: theme.textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          key: const Key('chart_kg_card'),
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.reportsChartKgTitle,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 180,
                  child: CustomPaint(
                    key: const Key('chart_kg_painter'),
                    painter: _MonthlyKgBarChartPainter(points: points),
                  ),
                ),
                const SizedBox(height: 8),
                _MonthLabelsRow(points: points),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTheme.cardGap),
        Card(
          key: const Key('chart_price_card'),
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.reportsChartPriceTitle,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 180,
                  child: CustomPaint(
                    key: const Key('chart_price_painter'),
                    painter: _MonthlyAvgPriceLineChartPainter(points: points),
                  ),
                ),
                const SizedBox(height: 8),
                _MonthLabelsRow(points: points),
                const SizedBox(height: 10),
                for (final point in points)
                  if (point.hasData && point.averagePricePerKg != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            point.yearMonth,
                            style: theme.textTheme.bodyMedium,
                          ),
                          Text(
                            '${formatKg(point.nettoGram!)} • ${formatRupiah(point.averagePricePerKg!)}/kg',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthLabelsRow extends StatelessWidget {
  final List<MonthlyChartPoint> points;

  const _MonthLabelsRow({required this.points});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        for (final p in points)
          Expanded(
            child: Text(
              p.yearMonth.length >= 7 ? p.yearMonth.substring(5, 7) : p.yearMonth,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

class _MonthlyKgBarChartPainter extends CustomPainter {
  final List<MonthlyChartPoint> points;

  const _MonthlyKgBarChartPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    var maxGram = 0;
    for (final p in points) {
      if (p.nettoGram != null && p.nettoGram! > maxGram) {
        maxGram = p.nettoGram!;
      }
    }
    if (maxGram <= 0) return;

    final baselinePaint = Paint()
      ..color = AppTheme.borderColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 4),
      Offset(size.width, size.height - 4),
      baselinePaint,
    );

    final barPaint = Paint()..color = AppTheme.primaryColor;
    final slotWidth = size.width / points.length;
    final barWidth = (slotWidth * 0.52).clamp(10.0, 36.0);
    final usableHeight = size.height - 16;

    for (var i = 0; i < points.length; i++) {
      final gram = points[i].nettoGram;
      if (gram == null || gram <= 0) continue; // Empty month stays empty.
      final ratio = gram / maxGram;
      final barHeight = (usableHeight * ratio).clamp(4.0, usableHeight);
      final left = i * slotWidth + (slotWidth - barWidth) / 2;
      final top = size.height - 4 - barHeight;
      final rect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(6),
      );
      canvas.drawRRect(rect, barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyKgBarChartPainter oldDelegate) =>
      oldDelegate.points != points;
}

class _MonthlyAvgPriceLineChartPainter extends CustomPainter {
  final List<MonthlyChartPoint> points;

  const _MonthlyAvgPriceLineChartPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    var maxPrice = 0;
    for (final p in points) {
      if (p.averagePricePerKg != null && p.averagePricePerKg! > maxPrice) {
        maxPrice = p.averagePricePerKg!;
      }
    }
    if (maxPrice <= 0) return;

    final baselinePaint = Paint()
      ..color = AppTheme.borderColor
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(0, size.height - 4),
      Offset(size.width, size.height - 4),
      baselinePaint,
    );

    final linePaint = Paint()
      ..color = AppTheme.darkGreenColor
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final dotPaint = Paint()..color = AppTheme.darkGreenColor;

    final slotWidth = size.width / points.length;
    final usableHeight = size.height - 20;

    Offset pointOffset(int index) {
      final price = points[index].averagePricePerKg!;
      final ratio = price / maxPrice;
      final x = index * slotWidth + slotWidth / 2;
      final y = size.height - 8 - (usableHeight * ratio);
      return Offset(x, y);
    }

    // Draw each contiguous non-empty segment separately so empty months leave
    // visible gaps instead of being bridged (`UC-14-T3`).
    final segments = segmentNonEmptyChartIndices(points);
    for (final segment in segments) {
      if (segment.length >= 2) {
        final path = Path();
        final first = pointOffset(segment.first);
        path.moveTo(first.dx, first.dy);
        for (var j = 1; j < segment.length; j++) {
          final pt = pointOffset(segment[j]);
          path.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(path, linePaint);
      }
      for (final idx in segment) {
        canvas.drawCircle(pointOffset(idx), 5, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyAvgPriceLineChartPainter oldDelegate) =>
      oldDelegate.points != points;
}

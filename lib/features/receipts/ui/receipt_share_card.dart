import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/core/money/money.dart';
import 'package:bukutimbang/core/weight/weight.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';

/// Captures a [RepaintBoundary] identified by [boundaryKey] into PNG bytes so
/// the collector can share the receipt card as an image via WhatsApp or the
/// system share sheet (`UC-09-T3`).
Future<Uint8List?> captureReceiptCardPngBytes(
  GlobalKey boundaryKey, {
  double pixelRatio = 2.0,
}) async {
  final renderObject = boundaryKey.currentContext?.findRenderObject();
  if (renderObject is! RenderRepaintBoundary) return null;
  final image = await renderObject.toImage(pixelRatio: pixelRatio);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return byteData?.buffer.asUint8List();
}

/// High-contrast receipt card designed both for on-screen review and PNG image
/// export (`UC-09-T3`).
///
/// Always displays every weighing's bruto, tara, itemized deduction breakdown
/// (`potongan_timbangan`), netto, price/kg, adjustment line, and totals.
/// Optional [ReceiptDetail.paymentSummary] may be shown on the image because it
/// is sent directly to the member (never exposed on the public web link).
class ReceiptShareCard extends StatelessWidget {
  final ReceiptDetail detail;
  final GlobalKey? repaintBoundaryKey;

  const ReceiptShareCard({
    super.key,
    required this.detail,
    this.repaintBoundaryKey,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final receipt = detail.receipt;

    final cardContent = Container(
      key: const Key('receipt_share_card'),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        border: Border.all(color: AppTheme.borderColor),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Dark green hero summary ───────────────────────────────────
          Container(
            decoration: BoxDecoration(
              color: AppTheme.darkGreenColor,
              borderRadius: BorderRadius.circular(18),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  detail.businessName,
                  style: const TextStyle(
                    color: AppTheme.onDarkGreenMutedColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    receipt.totalValueRupiah != null
                        ? formatRupiah(receipt.totalValueRupiah!)
                        : l10n.receiptPricePendingText,
                    key: const Key('receipt_card_total_value'),
                    style: const TextStyle(
                      color: AppTheme.onPrimaryColor,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  formatKg(receipt.totalNettoGram),
                  key: const Key('receipt_card_total_netto'),
                  style: const TextStyle(
                    color: AppTheme.highlightAccentColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── Metadata rows ─────────────────────────────────────────────
          if (receipt.number.isNotEmpty)
            _MetaRow(
              label: l10n.receiptNumberLabel,
              value: receipt.number,
              valueKey: const Key('receipt_card_number'),
            ),
          _MetaRow(
            label: l10n.receiptMemberLabel,
            value: detail.memberName,
          ),
          if (receipt.delivererName != null &&
              receipt.delivererName!.trim().isNotEmpty)
            _MetaRow(
              label: l10n.receiptDelivererLabel,
              value: receipt.delivererName!,
            ),
          _MetaRow(
            label: l10n.receiptDateLabel,
            value: detail.sessionDateYmd,
          ),
          if (detail.locationName.isNotEmpty)
            _MetaRow(
              label: l10n.receiptLocationLabel,
              value: detail.locationName,
            ),

          const Divider(height: 24, color: AppTheme.borderColor),

          // ── Itemized weighings & deduction breakdown ──────────────────
          Text(
            l10n.receiptWeighingsTitle,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < detail.lines.length; i++) ...[
            if (i > 0) const Divider(height: 20, color: AppTheme.borderColor),
            _WeighingLineBlock(line: detail.lines[i]),
          ],

          // ── Adjustment line (separate row per UC-08/UC-09) ────────────
          if (receipt.adjustmentRupiah != 0) ...[
            const Divider(height: 20, color: AppTheme.borderColor),
            _MetaRow(
              label: receipt.adjustmentNote ?? l10n.receiptAdjustmentLabel,
              value: formatRupiah(receipt.adjustmentRupiah),
              valueKey: const Key('receipt_card_adjustment'),
            ),
          ],

          // ── Optional payment summary (allowed on image, never web) ────
          if (detail.paymentSummary != null) ...[
            const Divider(height: 20, color: AppTheme.borderColor),
            _MetaRow(
              label: l10n.receiptPaymentPaidLabel,
              value: formatRupiah(detail.paymentSummary!.paidRupiah),
            ),
            _MetaRow(
              label: l10n.receiptPaymentRemainingLabel,
              value: formatRupiah(detail.paymentSummary!.remainingRupiah),
            ),
          ],
        ],
      ),
    );

    if (repaintBoundaryKey == null) {
      return cardContent;
    }
    return RepaintBoundary(
      key: repaintBoundaryKey,
      child: cardContent,
    );
  }
}

class _MetaRow extends StatelessWidget {
  final String label;
  final String value;
  final Key? valueKey;

  const _MetaRow({
    required this.label,
    required this.value,
    this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Flexible(
            child: Text(label, style: theme.textTheme.bodyMedium),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              key: valueKey,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeighingLineBlock extends StatelessWidget {
  final ReceiptWeighingLine line;

  const _WeighingLineBlock({required this.line});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final item = line.item;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                '#${item.sequence} ${line.qualityName}'.trim(),
                style: theme.textTheme.titleMedium,
              ),
            ),
            Text(
              item.valueRupiah != null
                  ? formatRupiah(item.valueRupiah!)
                  : l10n.receiptPricePendingText,
              style: theme.textTheme.titleMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _SubRow(
          label: l10n.receiptBrutoLabel,
          value: formatKg(item.brutoGram),
        ),
        if (item.taraGram > 0)
          _SubRow(
            label: l10n.receiptTaraLabel,
            value: '-${formatKg(item.taraGram)}',
          ),
        for (final d in item.deductions)
          _SubRow(
            label: l10n.receiptDeductionLine(d.name),
            value: '-${formatKg(d.resultGram)}',
            indent: true,
          ),
        _SubRow(
          label: l10n.receiptNettoLabel,
          value: item.pricePerKg != null
              ? '${formatKg(item.nettoGram)} × ${l10n.receiptPricePerKgLabel(formatRupiah(item.pricePerKg!))}'
              : formatKg(item.nettoGram),
          bold: true,
        ),
        if (item.hasSpecialPrice)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${l10n.weighingSpecialPriceBadge}: ${item.priceReason}',
              style: const TextStyle(
                color: AppTheme.warningTextColor,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _SubRow extends StatelessWidget {
  final String label;
  final String value;
  final bool indent;
  final bool bold;

  const _SubRow({
    required this.label,
    required this.value,
    this.indent = false,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(left: indent ? 12 : 0, bottom: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                color: bold
                    ? AppTheme.textColor
                    : AppTheme.secondaryTextColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                color: bold
                    ? AppTheme.textColor
                    : AppTheme.secondaryTextColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

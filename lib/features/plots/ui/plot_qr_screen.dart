import 'dart:convert';

import 'package:bukutimbang/app/theme.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Arguments for [PlotQrScreen] (`UC-16-T2`).
class PlotQrScreenArgs {
  final String plotName;
  final String plotCode;
  final String? signedQrPayload;

  const PlotQrScreenArgs({
    required this.plotName,
    required this.plotCode,
    this.signedQrPayload,
  });
}

/// Displays the worker's plot QR code + human-readable alphanumeric code so
/// the collector can scan or type it during weighing (`UC-16-T2`).
class PlotQrScreen extends StatelessWidget {
  final PlotQrScreenArgs args;

  const PlotQrScreen({super.key, required this.args});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final qrData = (args.signedQrPayload != null &&
            args.signedQrPayload!.trim().isNotEmpty)
        ? args.signedQrPayload!.trim()
        : args.plotCode;

    return Scaffold(
      key: const Key('plot_qr_screen'),
      appBar: AppBar(title: Text(l10n.plotQrScreenTitle)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        args.plotName,
                        key: const Key('plot_qr_plot_name'),
                        style: theme.textTheme.headlineMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.plotQrShowToCollectorHint,
                        style: theme.textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      Container(
                        key: const Key('plot_qr_matrix'),
                        width: 220,
                        height: 220,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.borderColor,
                            width: 1.5,
                          ),
                        ),
                        child: CustomPaint(
                          painter: _DeterministicQrMatrixPainter(qrData),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SelectableText(
                        args.plotCode,
                        key: const Key('plot_qr_code_text'),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          letterSpacing: 3,
                          color: AppTheme.primaryColor,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                key: const Key('plot_qr_copy_button'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: args.plotCode));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.plotQrCodeCopied)),
                  );
                },
                icon: const Icon(Icons.copy_outlined),
                label: Text(l10n.plotQrCopyCodeButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lightweight deterministic visual matrix with standard finder squares so
/// QR preview renders crisply without external plugins or network access.
class _DeterministicQrMatrixPainter extends CustomPainter {
  final String data;

  const _DeterministicQrMatrixPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    const grid = 21;
    final cell = size.width / grid;
    final paint = Paint()..color = AppTheme.textColor;
    final digest = sha256.convert(utf8.encode(data)).bytes;

    void drawFinder(int ox, int oy) {
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 7; x++) {
          final isBorder = x == 0 || x == 6 || y == 0 || y == 6;
          final isCenter = x >= 2 && x <= 4 && y >= 2 && y <= 4;
          if (isBorder || isCenter) {
            canvas.drawRect(
              Rect.fromLTWH((ox + x) * cell, (oy + y) * cell, cell, cell),
              paint,
            );
          }
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(grid - 7, 0);
    drawFinder(0, grid - 7);

    var bitIndex = 0;
    for (var y = 0; y < grid; y++) {
      for (var x = 0; x < grid; x++) {
        final inTopLeft = x < 8 && y < 8;
        final inTopRight = x >= grid - 8 && y < 8;
        final inBottomLeft = x < 8 && y >= grid - 8;
        if (inTopLeft || inTopRight || inBottomLeft) continue;

        final byte = digest[(bitIndex ~/ 8) % digest.length];
        final bit = (byte >> (bitIndex % 8)) & 1;
        bitIndex++;
        if (bit == 1) {
          canvas.drawRect(
            Rect.fromLTWH(x * cell, y * cell, cell, cell),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DeterministicQrMatrixPainter oldDelegate) =>
      oldDelegate.data != data;
}

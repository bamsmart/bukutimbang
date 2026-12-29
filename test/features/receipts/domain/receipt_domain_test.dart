import 'dart:math';

import 'package:bukutimbang/features/receipts/domain/receipt_link.dart';
import 'package:bukutimbang/features/receipts/domain/receipt_models.dart';
import 'package:bukutimbang/features/weighing/domain/weighing_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeShareFallback implements SystemShareFallback {
  String? lastText;
  String? lastSubject;
  int calls = 0;

  @override
  Future<bool> share({
    required String text,
    String? imagePath,
    String? subject,
  }) async {
    calls++;
    lastText = text;
    lastSubject = subject;
    return true;
  }
}

void main() {
  group('UC-09 receipt domain rules', () {
    test('per-device receipt numbering avoids collisions across two devices', () {
      expect(formatReceiptNumber('k7qd', 1), 'K7QD-0001');
      expect(formatReceiptNumber('K7QD', 12), 'K7QD-0012');
      expect(formatReceiptNumber('M2AB', 1), 'M2AB-0001');
      expect(
        formatReceiptNumber('K7QD', 1),
        isNot(formatReceiptNumber('M2AB', 1)),
      );
      expect(parseReceiptSequence('K7QD-0012', 'K7QD'), 12);
      expect(parseReceiptSequence('M2AB-0012', 'K7QD'), isNull);
    });

    test('valid status transitions follow skema-data.md', () {
      expect(
        isValidReceiptStatusTransition(ReceiptStatus.draft, ReceiptStatus.locked),
        isTrue,
      );
      expect(
        isValidReceiptStatusTransition(
          ReceiptStatus.draft,
          ReceiptStatus.pricePending,
        ),
        isTrue,
      );
      expect(
        isValidReceiptStatusTransition(
          ReceiptStatus.pricePending,
          ReceiptStatus.locked,
        ),
        isTrue,
      );
      expect(
        isValidReceiptStatusTransition(
          ReceiptStatus.locked,
          ReceiptStatus.cancelled,
        ),
        isTrue,
      );
      expect(
        isValidReceiptStatusTransition(
          ReceiptStatus.locked,
          ReceiptStatus.draft,
        ),
        isFalse,
      );
      expect(
        isValidReceiptStatusTransition(
          ReceiptStatus.cancelled,
          ReceiptStatus.locked,
        ),
        isFalse,
      );
    });

    test('UC-09-T7 & T8: resolves feedback status accurately', () {
      expect(resolveFeedbackStatus(null), ReceiptFeedbackStatus.none);
      expect(
        resolveFeedbackStatus(
          const ReceiptFeedback(
            id: 'f1',
            businessId: 'b1',
            receiptId: 'n1',
            type: ReceiptFeedbackType.matched,
            createdAt: '2026-12-28T09:00:00Z',
          ),
        ),
        ReceiptFeedbackStatus.matched,
      );
      expect(
        resolveFeedbackStatus(
          const ReceiptFeedback(
            id: 'f2',
            businessId: 'b1',
            receiptId: 'n1',
            type: ReceiptFeedbackType.disputed,
            message: 'Berat kurang 2 kg',
            createdAt: '2026-12-28T09:00:00Z',
          ),
        ),
        ReceiptFeedbackStatus.disputed,
      );
      expect(
        resolveFeedbackStatus(
          const ReceiptFeedback(
            id: 'f3',
            businessId: 'b1',
            receiptId: 'n1',
            type: ReceiptFeedbackType.disputed,
            message: 'Berat kurang 2 kg',
            reply: 'Sudah dipotong air 5%',
            repliedAt: '2026-12-28T10:00:00Z',
            createdAt: '2026-12-28T09:00:00Z',
          ),
        ),
        ReceiptFeedbackStatus.disputedReplied,
      );
    });

    test('UC-09-T8 & K4: resolves two consecutive corrections in a chain', () {
      const r1 = Receipt(
        id: 'n1',
        businessId: 'b1',
        sessionId: 's1',
        memberId: 'm1',
        number: 'K7QD-0001',
        status: ReceiptStatus.cancelled,
        totalNettoGram: 95000,
        adjustmentRupiah: 0,
        totalValueRupiah: 1330000,
        rootReceiptId: 'n1',
        createdAt: '2026-12-28T08:00:00Z',
        deviceCode: 'K7QD',
      );
      const r2 = Receipt(
        id: 'n2',
        businessId: 'b1',
        sessionId: 's1',
        memberId: 'm1',
        number: 'K7QD-0002',
        status: ReceiptStatus.cancelled,
        totalNettoGram: 94000,
        adjustmentRupiah: 0,
        totalValueRupiah: 1316000,
        rootReceiptId: 'n1',
        correctsReceiptId: 'n1',
        createdAt: '2026-12-28T09:00:00Z',
        deviceCode: 'K7QD',
      );
      const r3 = Receipt(
        id: 'n3',
        businessId: 'b1',
        sessionId: 's1',
        memberId: 'm1',
        number: 'K7QD-0003',
        status: ReceiptStatus.locked,
        totalNettoGram: 96000,
        adjustmentRupiah: 0,
        totalValueRupiah: 1344000,
        rootReceiptId: 'n1',
        correctsReceiptId: 'n2',
        createdAt: '2026-12-28T10:00:00Z',
        deviceCode: 'K7QD',
      );

      final resolved = resolveLatestReplacementReceipt(
        original: r1,
        replacementsByOldId: {'n1': r2, 'n2': r3},
      );
      expect(resolved.id, 'n3');
      expect(resolved.number, 'K7QD-0003');
    });

    test('UC-09-T4: token has >= 128 bits entropy and hash differs from raw token', () {
      final token = generateReceiptToken(random: Random(42));
      expect(token.length, greaterThanOrEqualTo(32)); // 24 bytes = 192 bits
      final hash = hashReceiptToken(token);
      expect(hash.length, 64); // SHA-256 hex
      expect(hash, isNot(contains(token)));

      final url = buildReceiptShareUrl(
        baseWebUrl: 'https://nota.bukutimbang.id/',
        rawToken: token,
      );
      expect(url.path, '/nota.html');
      expect(url.queryParameters['token'], token);
    });

    test('UC-09-T8: falls back to system share menu when WhatsApp is unavailable', () async {
      final fallback = _FakeShareFallback();
      final launcher = ReceiptShareLauncher(
        launchExternalUri: (_) async => false,
        fallback: fallback,
      );

      final channel = await launcher.shareReceipt(
        whatsappNumber: '081234567890',
        message: 'Nota K7QD-0001\nhttps://nota.bukutimbang.id/nota.html?token=abc',
        subject: 'K7QD-0001',
      );

      expect(channel, ReceiptShareChannel.systemFallback);
      expect(fallback.calls, 1);
      expect(fallback.lastText, contains('K7QD-0001'));
    });

    test('UC-09-T4: launches WhatsApp directly when available', () async {
      Uri? openedUri;
      final fallback = _FakeShareFallback();
      final launcher = ReceiptShareLauncher(
        launchExternalUri: (uri) async {
          openedUri = uri;
          return true;
        },
        fallback: fallback,
      );

      final channel = await launcher.shareReceipt(
        whatsappNumber: '0812-3456-7890',
        message: 'Nota K7QD-0001',
      );

      expect(channel, ReceiptShareChannel.whatsapp);
      expect(openedUri?.host, 'wa.me');
      expect(openedUri?.path, '/6281234567890');
      expect(fallback.calls, 0);
    });
  });
}

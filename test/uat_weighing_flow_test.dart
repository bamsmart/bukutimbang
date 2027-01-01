import 'dart:io';

import 'package:bukutimbang/app/app.dart';
import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/weighing/ui/weighing_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart';

/// Walks the collector's main path through the real router and a real local
/// database: home, session, member, weighing, resume a draft, lock.
void main() {
  late PowerSyncDatabase db;
  late Directory dir;

  // Outside the test body: closing inside its fake clock never completes.
  tearDownAll(() async {
    await db.close().timeout(const Duration(seconds: 5), onTimeout: () {});
    await dir.delete(recursive: true);
  });

  testWidgets('UC-08: dari beranda sampai nota terkunci, draf bisa dilanjutkan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('bt_flow_');
      db = await openLocalDatabase(path: '${dir.path}/flow.db');
      for (final sql in [
        "INSERT INTO bisnis (id, nama, komoditas, pemilik_akun_id, pembulatan_gram, boleh_ubah_potongan) VALUES ('biz', 'UD Maju', 'karet', 'acc', 0, 1)",
        "INSERT INTO tempat (id, bisnis_id, nama, aktif) VALUES ('loc', 'biz', 'Pasar', 1)",
        "INSERT INTO kualitas (id, bisnis_id, nama, aktif) VALUES ('q1', 'biz', 'Bagus', 1)",
        "INSERT INTO anggota (id, bisnis_id, nama, keadaan_utang, aktif, dibuat_pada) VALUES ('mem', 'biz', 'Darto', 'normal', 1, '2026-12-01')",
        "INSERT INTO harga (id, bisnis_id, kualitas_id, berlaku_dari, berlaku_sampai, harga_per_kg, dibuat_pada) VALUES ('h', 'biz', 'q1', '2026-12-28', '2026-12-28', 10000, '2026-12-28')",
      ]) {
        await db.execute(sql);
      }
    });

    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> tap(String key) async {
      final target = find.byKey(Key(key));
      for (var i = 0; i < 5 && target.evaluate().isEmpty; i++) {
        await settle();
      }
      expect(target, findsOneWidget, reason: 'tombol $key tidak ada di layar');
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await settle();
    }

    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await settle();
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          clockProvider.overrideWithValue(
            FixedClock(DateTime.utc(2026, 12, 28, 5)),
          ),
          sessionControllerProvider.overrideWith(
            () => SessionController(
              initialSession: const UserSession(
                accountId: 'acc',
                name: 'Bams',
                deviceId: 'dev',
                deviceCode: 'K7QD',
                activeMode: AppMode.collector,
                signedInAt: '2026-12-28T00:00:00Z',
                consentVersion: currentConsentVersion,
                consentAcceptedAt: '2026-12-28T00:00:00Z',
              ),
            ),
          ),
        ],
        child: const BukuTimbangApp(),
      ),
    );
    await settle();

    await tap('collector_weigh_now_button');
    await tap('start_weighing_button');
    await tap('session_member_mem');

    // Opening the screen writes nothing yet.
    Future<List<Map<String, Object?>>> rows(String sql) async =>
        (await tester.runAsync(() => db.getAll(sql)))!;
    expect(await rows('SELECT id FROM nota'), isEmpty);

    for (final k in ['5', '0']) {
      await tap('keypad_$k');
    }
    await tap('weighing_add_item_button');
    await tester.enterText(
      find.byKey(const Key('weighing_adjustment_field')),
      '-5000',
    );
    await tester.enterText(
      find.byKey(const Key('weighing_adjustment_note_field')),
      'Ongkos',
    );
    await tap('weighing_finish_button');
    expect(find.byKey(const Key('receipt_review_screen')), findsOneWidget);

    // Leave without locking, then come back to the draft.
    for (var i = 0; i < 2; i++) {
      await back();
    }
    final id = (await rows('SELECT id FROM nota')).single['id'];
    await tap('session_member_mem');
    await tap('resume_draft_continue');
    expect(find.byType(WeighingScreen), findsOneWidget);

    // A typed weight that was not added yet must never be left behind.
    for (final k in ['1', '0']) {
      await tap('keypad_$k');
    }
    await tap('weighing_finish_button');
    expect(find.byKey(const Key('weighing_pending_dialog')), findsOneWidget);
    expect(find.byKey(const Key('receipt_review_screen')), findsNothing);
    await tap('weighing_confirm_dialog_ok');
    expect(find.byKey(const Key('receipt_review_screen')), findsOneWidget);

    // The adjustment typed before leaving is still there.
    var nota = (await rows('SELECT * FROM nota')).single;
    expect(nota['id'], id);
    expect(nota['penyesuaian'], -5000);
    expect(nota['total_netto_gram'], 60000);
    expect(nota['total_nilai'], 595000);

    await tap('lock_receipt_button');
    nota = (await rows('SELECT * FROM nota')).single;
    expect(nota['status'], 'terkunci');

    // Cancelling a payment must not break the screen while the dialog closes.
    await tap('pay_receipt_button');
    // The "nota terkunci" message covers the button for a few seconds.
    for (var i = 0; i < 4; i++) {
      await settle();
    }
    await tap('pay_submit_button');
    final group = (await rows(
      "SELECT kelompok_bayar_id AS g FROM buku_kas WHERE jenis = 'bayar_tunai'",
    )).single['g'];
    await tap('cancel_payment_group_$group');
    await tester.enterText(
      find.byKey(const Key('cancel_payment_reason_field')),
      'Salah catat',
    );
    // The phone keyboard closes together with the dialog.
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await settle();
    await tester.tap(find.byKey(const Key('cancel_payment_confirm_button')));
    await tester.pump();
    tester.view.resetViewInsets();
    await settle();
    await settle();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('pay_receipt_button')), findsOneWidget);

    // Back from a locked receipt returns to the session, not to the draft.
    await back();
    expect(find.byType(WeighingScreen), findsNothing);
    await tap('close_session_button');
    expect(
      (await rows('SELECT status FROM sesi_timbang')).single['status'],
      'tutup',
    );
    expect(tester.takeException(), isNull);

    // Stop the app's database watchers before tearDownAll closes the file.
    await tester.pumpWidget(const SizedBox());
    await settle();
  });
}

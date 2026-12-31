import 'dart:async';
import 'dart:io';

import 'package:bukutimbang/core/db/database.dart';
import 'package:bukutimbang/core/identity/id_generator.dart';
import 'package:bukutimbang/core/photo/evidence_photo_picker.dart';
import 'package:bukutimbang/core/photo/photo_queue.dart';
import 'package:bukutimbang/core/time/clock.dart';
import 'package:bukutimbang/features/account/domain/consent_policy.dart';
import 'package:bukutimbang/features/account/domain/user_session.dart';
import 'package:bukutimbang/features/account/ui/session_controller.dart';
import 'package:bukutimbang/features/calendar/domain/calendar_models.dart';
import 'package:bukutimbang/features/calendar/ui/task_detail_screen.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/garden/domain/harvest_models.dart';
import 'package:bukutimbang/features/garden/ui/record_harvest_screen.dart';
import 'package:bukutimbang/features/garden/ui/record_sale_screen.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:bukutimbang/features/plots/ui/register_plot_screen.dart';
import 'package:bukutimbang/features/remittances/data/remittance_repository.dart';
import 'package:bukutimbang/features/remittances/domain/remittance_models.dart';
import 'package:bukutimbang/features/remittances/ui/send_remittance_screen.dart';
import 'package:bukutimbang/features/settlement/domain/settlement_calculator.dart';
import 'package:bukutimbang/features/settlement/ui/settlement_screen.dart';
import 'package:bukutimbang/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:powersync/powersync.dart';

final _bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xD9]);

class _FakePicker implements EvidencePhotoPicker {
  final bool denied;
  final List<bool> fromCameraCalls = [];

  _FakePicker({this.denied = false});

  @override
  Future<TakenPhoto?> pick({required bool fromCamera}) async {
    fromCameraCalls.add(fromCamera);
    if (denied) throw PlatformException(code: 'camera_access_denied');
    return TakenPhoto(localPath: '/photos/real.jpg', bytes: _bytes);
  }
}

class _FakeImagePicker implements ImagePicker {
  final XFile file;
  ImageSource? source;

  _FakeImagePicker(this.file);

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    this.source = source;
    return file;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records the arguments of the single save call each screen makes.
class _RecordingRepository
    implements ExpenseRepository, RemittanceRepository, PlotRepository {
  final List<Map<Symbol, dynamic>> saves = [];

  @override
  Future<List<KnownWorkerOption>> listKnownWorkers(String ownerAccountId) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) {
    saves.add(invocation.namedArguments);
    return Completer<Never>().future;
  }
}

class _NoopUploader implements PhotoUploader {
  @override
  Future<void> upload({
    required String localPath,
    required String serverPath,
  }) async {}
}

const _session = UserSession(
  accountId: 'acc-1',
  name: 'Pak Hendra',
  deviceId: 'dev-1',
  deviceCode: 'OWN1',
  activeMode: AppMode.owner,
  signedInAt: '2026-12-28T07:00:00Z',
  consentVersion: currentConsentVersion,
  consentAcceptedAt: '2026-12-28T07:00:00Z',
);

const _tenancy = WorkerTenancyOverview(
  plot: Plot(
    id: 'p1',
    ownerAccountId: 'owner-1',
    name: 'Kebun A',
    commodity: PlotCommodity.oilPalm,
    areaM2: 20000,
    alreadyProducing: true,
    maxIdleDays: 14,
    maxRemitDays: 3,
    status: PlotStatus.active,
    createdAt: '2026-01-01T00:00:00Z',
  ),
  tenancy: Tenancy(
    id: 'g1',
    plotId: 'p1',
    workerName: 'Mas Joko',
    wageMode: WageMode.shareCrop,
    paymentMethod: SharePaymentMethod.viaWorker,
    startDateYmd: '2026-01-01',
    status: TenancyStatus.active,
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

const _expenseScreen = AddExpenseScreen(
  args: AddExpenseArgs(
    plotId: 'p1',
    plotShareOwnerBp: 5000,
    isOwner: true,
    actorAccountId: 'acc-1',
    deviceCode: 'OWN1',
  ),
);

const _saleScreen = RecordSaleScreen(
  args: RecordSaleArgs(primaryTenancy: _tenancy, allActiveTenancies: [_tenancy]),
);

TaskDetailScreen _taskScreen({
  bool isOwner = false,
  Future<void> Function(ActivityCompletionSubmission)? onComplete,
}) => TaskDetailScreen(
  args: TaskDetailArgs(
    activity: const CareActivity(
      id: 'act-1',
      plotId: 'p1',
      plotName: 'Kebun A',
      commodity: PlotCommodity.oilPalm,
      taskName: 'Tebas rumput',
      plannedDateYmd: '2026-07-01',
      status: CareActivityStatus.approved,
      createdAt: '2026-06-20T00:00:00Z',
    ),
    isOwner: isOwner,
    actorAccountId: 'acc-1',
    deviceCode: 'OWN1',
  ),
  onCompleteOverride: onComplete,
);

void main() {
  late _FakePicker picker;
  late _RecordingRepository repo;

  setUp(() {
    picker = _FakePicker();
    repo = _RecordingRepository();
  });

  Future<void> show(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          evidencePhotoPickerProvider.overrideWithValue(picker),
          expenseRepositoryProvider.overrideWithValue(repo),
          remittanceRepositoryProvider.overrideWithValue(repo),
          plotRepositoryProvider.overrideWithValue(repo),
          sessionControllerProvider.overrideWith(
            () => SessionController(initialSession: _session),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('id'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String key, String text) async {
    await tester.enterText(find.byKey(Key(key)), text);
    await tester.pump();
  }

  group('photo buttons open the real camera or gallery', () {
    testWidgets('harvest uses the camera and shows the photo is attached', (
      tester,
    ) async {
      await show(
        tester,
        const RecordHarvestScreen(args: RecordHarvestArgs(tenancy: _tenancy)),
      );
      await tap(tester, 'harvest_capture_photo_button');
      expect(picker.fromCameraCalls, [true]);
      expect(
        find.byKey(const Key('harvest_photo_attached_badge')),
        findsOneWidget,
      );
    });

    testWidgets('sale receipt uses the camera or the gallery', (tester) async {
      await show(tester, _saleScreen);
      await tap(tester, 'sale_camera_photo_button');
      expect(find.byKey(const Key('sale_photo_attached_badge')), findsOneWidget);
      await tap(tester, 'sale_gallery_photo_button');
      expect(find.byKey(const Key('sale_from_gallery_badge')), findsOneWidget);
      expect(picker.fromCameraCalls, [true, false]);
    });

    testWidgets('a blocked camera is explained and attaches nothing', (
      tester,
    ) async {
      picker = _FakePicker(denied: true);
      await show(tester, _saleScreen);
      await tap(tester, 'sale_camera_photo_button');
      expect(find.textContaining('Foto belum terambil'), findsOneWidget);
      expect(find.byKey(const Key('sale_photo_attached_badge')), findsNothing);
    });

    testWidgets('expense saves the photo and its fingerprint', (tester) async {
      await show(tester, _expenseScreen);
      await tap(tester, 'expense_category_pupuk');
      await type(tester, 'expense_amount_field', '150000');
      await tap(tester, 'expense_next_button');
      await tap(tester, 'expense_photo_button');
      expect(picker.fromCameraCalls, [true]);
      await tap(tester, 'expense_save_button');
      expect(repo.saves.single[#photoPath], '/photos/real.jpg');
      expect(repo.saves.single[#photoSha256], computePhotoSha256Hex(_bytes));
    });

    testWidgets('garden task sends the photo that was taken', (tester) async {
      ActivityCompletionSubmission? sent;
      await show(tester, _taskScreen(onComplete: (s) async => sent = s));
      await tap(tester, 'task_capture_photo_button');
      await tap(tester, 'task_complete_button');
      expect(sent!.photoPath, '/photos/real.jpg');
    });

    testWidgets('paper settlement unlocks in either order', (tester) async {
      String? sent;
      await show(
        tester,
        SettlementScreen(
          args: const SettlementScreenArgs(
            tenancyId: 'g1',
            isOwner: true,
            actorAccountId: 'acc-1',
            deviceCode: 'OWN1',
          ),
          preloadedSettlement: const SettlementRecord(
            id: 'set-1',
            plotId: 'p1',
            tenancyId: 'g1',
            remainingShareRupiah: 665000,
            reimbursementRupiah: 0,
            totalLoanRupiah: 0,
            loanDeductionRupiah: 0,
            ownerPaysRupiah: 665000,
            createdAt: '2026-07-10T10:00:00Z',
          ),
          // Only a worker without an account (or deceased) agrees on paper.
          preloadedWorkerOnPaper: true,
          onApproveOverride: (_, _, photo) async => sent = photo,
        ),
      );
      await tap(tester, 'settlement_paper_photo_button');
      await type(tester, 'settlement_rep_name_field', 'Siti');
      await tap(tester, 'settlement_paper_approve_button');
      expect(sent, '/photos/real.jpg');
    });

    testWidgets('remittance proof comes from the gallery, not typed text', (
      tester,
    ) async {
      await show(
        tester,
        const SendRemittanceScreen(
          args: SendRemittanceArgs(
            plotId: 'p1',
            tenancyId: 'g1',
            plotReceiptId: 'nl-1',
            remainingOwnerShareRupiah: 665000,
            preloadedRemainingKasbonRupiah: 0,
            preloadedBankAccount: OwnerBankAccount(
              id: 'rek-1',
              plotId: 'p1',
              bank: 'BRI',
              accountNumber: '0011223344',
              accountHolderName: 'Haji Rahman',
              createdAt: '2026-06-01T10:00:00Z',
            ),
          ),
        ),
      );
      await tap(tester, 'remit_proof_gallery_button');
      expect(find.byKey(const Key('remit_proof_attached_badge')), findsOneWidget);
      await tap(tester, 'remit_send_button');
      expect(picker.fromCameraCalls, [false]);
      expect(repo.saves.single[#proofPath], '/photos/real.jpg');
    });

    testWidgets('new plot keeps the photographed paper agreement', (
      tester,
    ) async {
      await show(tester, const RegisterPlotScreen());
      await type(tester, 'plot_name_field', 'Kebun Simpang');
      await type(tester, 'plot_area_field', '2');
      await tap(tester, 'register_plot_primary_button');
      await type(tester, 'plot_worker_name_field', 'Mas Joko');
      await tap(tester, 'plot_paper_photo_button');
      expect(picker.fromCameraCalls, [true]);
      expect(find.text('Foto perjanjian kertas terlampir'), findsOneWidget);
    });
  });

  group('incomplete forms say what is missing', () {
    testWidgets('sale without collector and weight', (tester) async {
      await show(tester, _saleScreen);
      await tap(tester, 'sale_next_button');
      expect(find.text('Isi nama pengepul dan berat bersih dulu.'), findsOneWidget);
    });

    testWidgets('expense without a name, then without an amount', (
      tester,
    ) async {
      await show(tester, _expenseScreen);
      await tap(tester, 'expense_other_button');
      expect(
        find.text('Tulis dulu barang atau keperluannya.'),
        findsOneWidget,
      );
      await tap(tester, 'expense_category_pupuk');
      await tap(tester, 'expense_next_button');
      expect(find.text('Jumlah rupiah belum diisi.'), findsOneWidget);
      expect(repo.saves, isEmpty);
    });

    testWidgets('postponing without a reason, then without a date', (
      tester,
    ) async {
      await show(tester, _taskScreen(isOwner: true));
      await tap(tester, 'task_postpone_button');
      expect(find.text('Isi alasan penundaan dulu.'), findsOneWidget);
      await type(tester, 'task_postpone_reason_field', 'hujan');
      await tap(tester, 'task_postpone_button');
      expect(find.textContaining('Tanggal belum benar'), findsOneWidget);
    });
  });

  group('photo files and upload queue', () {
    late Directory dir;
    late PowerSyncDatabase db;
    final clock = FixedClock(DateTime.utc(2026, 12, 31, 3));

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('bukutimbang_evidence_');
      db = await openLocalDatabase(path: p.join(dir.path, 'photo.db'));
    });

    tearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    test('a picked photo is copied out of the cache', () async {
      final cached = File(p.join(dir.path, 'cache.jpg'))
        ..writeAsBytesSync(_bytes);
      final imagePicker = _FakeImagePicker(XFile(cached.path));
      final photo = await DeviceEvidencePhotoPicker(
        picker: imagePicker,
        idGenerator: SequenceIdGenerator(),
        resolvePhotoDirectory: () async => p.join(dir.path, 'photos'),
      ).pick(fromCamera: false);
      cached.deleteSync();
      expect(imagePicker.source, ImageSource.gallery);
      expect(File(photo!.localPath).readAsBytesSync(), _bytes);
    });

    test('the paper agreement photo is queued with the new plot', () async {
      final result = await PlotRepository(
        db: db,
        idGenerator: SequenceIdGenerator(),
        clock: clock,
      ).registerPlotWithTenancy(
        ownerAccountId: 'owner-1',
        ownerName: 'Pak Pemilik',
        deviceCode: 'dev-o',
        plotName: 'Kebun A',
        commodity: PlotCommodity.oilPalm,
        areaM2: 20000,
        workerSetupMode: WorkerSetupMode.noPhone,
        workerName: 'Mas Joko',
        ownerShareBp: 5000,
        agreementPhotoPath: '/photos/real.jpg',
      );
      final queued = await db.get('SELECT * FROM antrean_foto');
      expect(queued['tabel'], 'aturan_bagi');
      expect(queued['baris_id'], result.shareRule.id);
      expect(queued['path_hp'], '/photos/real.jpg');
    });

    test('one uploaded receipt photo updates both receipt rows', () async {
      await db.execute(
        "INSERT INTO nota_luar (id, foto_path) VALUES ('x1', '/photos/real.jpg')",
      );
      await db.execute(
        'INSERT INTO nota_lahan (id, nota_luar_id, foto_path) '
        "VALUES ('n1', 'x1', '/photos/real.jpg')",
      );
      await db.writeTransaction(
        (tx) => queueRecordPhoto(
          tx,
          id: 'q1',
          createdAt: clock.nowIsoUtc(),
          createdBy: 'acc-1',
          deviceCode: 'OWN1',
          table: 'nota_luar',
          rowId: 'x1',
          localPath: '/photos/real.jpg',
        ),
      );
      await PhotoQueueService(
        db: db,
        compressor: const PassThroughPhotoCompressor(),
        uploader: _NoopUploader(),
        clock: clock,
        idGenerator: SequenceIdGenerator(),
        resolvePhotoDirectory: () async => dir.path,
        currentAccountId: () => 'acc-1',
        currentDeviceCode: () => 'OWN1',
      ).processPending();
      for (final table in ['nota_luar', 'nota_lahan']) {
        final row = await db.get('SELECT foto_path FROM $table');
        expect(row['foto_path'], 'nota_luar/q1.jpg');
      }
    });
  });
}

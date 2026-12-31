import 'package:bukutimbang/features/expenses/data/expense_controls_repository.dart';
import 'package:bukutimbang/features/expenses/data/expense_repository.dart';
import 'package:bukutimbang/features/expenses/domain/expense_models.dart';
import 'package:bukutimbang/features/expenses/domain/work_cost_models.dart';
import 'package:bukutimbang/features/expenses/ui/add_expense_screen.dart';
import 'package:bukutimbang/features/expenses/ui/budget_actual_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expense_detail_screen.dart';
import 'package:bukutimbang/features/expenses/ui/expenses_screen.dart';
import 'package:bukutimbang/features/expenses/ui/record_wage_screen.dart';
import 'package:bukutimbang/features/expenses/ui/request_spending_screen.dart';
import 'package:bukutimbang/features/expenses/ui/tools_screen.dart';
import 'package:bukutimbang/features/expenses/ui/work_rates_screen.dart';
import 'package:bukutimbang/features/plots/data/plot_repository.dart';
import 'package:bukutimbang/features/plots/domain/plot_models.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/cost_screen_harness.dart';

PlotExpense _expense({
  String id = 'e1',
  String? payDateYmd = '2026-07-10',
  String createdBy = 'worker-1',
  double? quantity,
  String? approvedAt,
  String? permissionGrantedAt,
  List<ExpenseQuestion> questions = const [],
}) => PlotExpense(
  id: id,
  plotId: 'p1',
  tenancyId: 'g1',
  category: 'Pupuk',
  amountRupiah: 1000000,
  ownerPortionBp: 5000,
  paidBy: ExpensePayer.worker,
  payDateYmd: payDateYmd,
  group: ExpenseGroup.operational,
  quantityBought: quantity,
  unit: quantity == null ? null : 'karung',
  approvedAt: approvedAt,
  permissionGrantedAt: permissionGrantedAt,
  questions: questions,
  createdAt: '2026-07-10T03:00:00Z',
  createdBy: createdBy,
);

class _Expenses implements ExpenseRepository {
  List<PlotExpense> expenses = [];
  final List<(Symbol, Map<Symbol, dynamic>)> calls = [];
  bool fail = false;

  Map<Symbol, dynamic> only(Symbol method) =>
      calls.singleWhere((c) => c.$1 == method).$2;

  @override
  Future<List<PlotExpense>> listExpensesForPlot(String plotId) async =>
      expenses;

  @override
  Future<int> getReimbursementBalance({
    required String plotId,
    String? tenancyId,
  }) async => 0;

  @override
  Future<BudgetActualSummary> loadBudgetVsActual({
    required String plotId,
    required int year,
    String? todayYmd,
  }) async => _summary;

  Future<T> _save<T>(Invocation i, T value) async {
    if (fail) throw StateError('database locked');
    calls.add((i.memberName, i.namedArguments));
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation i) => switch (i.memberName) {
    #recordExpense => _save(i, (
      expense: _expense(),
      duplicateExpenseIds: <String>[],
      highUnitPrice: false,
    )),
    #recordSplitExpense => _save(
      i,
      <
        ({
          PlotExpense expense,
          List<String> duplicateExpenseIds,
          bool highUnitPrice,
        })
      >[],
    ),
    #approveExpense => _save(i, _expense()),
    #cancelApprovedExpense ||
    #rejectExpense ||
    #saveAnnualBudget => _save<void>(i, null),
    _ => super.noSuchMethod(i),
  };
}

class _Controls implements ExpenseControlsRepository {
  int? limit;
  List<WorkRate> rates = [];
  List<PlotTool> tools = [];
  List<DailyWorkerInput> workers = [];
  final List<(Symbol, Map<Symbol, dynamic>)> calls = [];

  Map<Symbol, dynamic> only(Symbol method) =>
      calls.singleWhere((c) => c.$1 == method).$2;

  @override
  Future<int?> getSpendingLimit(String tenancyId) async => limit;
  @override
  Future<List<WorkRate>> listWorkRates(String plotId) async => rates;
  @override
  Future<List<PlotTool>> listTools(String tenancyId) async => tools;
  @override
  Future<List<DailyWorkerInput>> listDailyWorkers(String id) async => workers;

  Future<T> _save<T>(Invocation i, T value) async {
    calls.add((i.memberName, i.namedArguments));
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation i) => switch (i.memberName) {
    #requestSpending || #addTool => _save(i, 'id'),
    #saveWorkRate => _save(i, _rate),
    #recordWage => _save(i, (
      expenseId: 'e',
      evaluation: const WageEvaluation(calculatedRupiah: 0, flags: []),
      maybeDeducted: false,
    )),
    #answerSpending ||
    #completeSpending ||
    #confirmGoodsArrived ||
    #setSpendingLimit ||
    #approveWorkRateAsWorker ||
    #checkTool => _save<void>(i, null),
    _ => super.noSuchMethod(i),
  };
}

Plot _plot(String id, String name, int areaM2) => Plot(
  id: id,
  ownerAccountId: 'owner-1',
  name: name,
  commodity: PlotCommodity.oilPalm,
  areaM2: areaM2,
  alreadyProducing: true,
  maxIdleDays: 14,
  maxRemitDays: 3,
  status: PlotStatus.active,
  createdAt: '2026-01-01T00:00:00Z',
);

class _Plots implements PlotRepository {
  @override
  Future<List<PlotDetail>> listOwnerPlots(String ownerAccountId) async => [
    PlotDetail(plot: _plot('p1', 'Kebun A', 20000), tenancies: const []),
    PlotDetail(plot: _plot('p2', 'Kebun B', 10000), tenancies: const []),
  ];

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const _rate = WorkRate(
  id: 'r1',
  plotId: 'p1',
  workName: 'Panen',
  unit: WorkUnit.weight,
  unitPriceRupiah: 250,
  effectiveFromYmd: '2026-01-01',
);

const _summary = BudgetActualSummary(
  plotId: 'p1',
  year: 2026,
  areaM2: 20000,
  totalBudgetRupiah: 5200000,
  totalActualRupiah: 5050000,
  varianceRupiah: -150000,
  costPerHectareRupiah: 2525000,
  completedTasksCount: 4,
  categories: [
    BudgetCategoryComparison(
      category: 'Pupuk',
      budgetRupiah: 3400000,
      actualRupiah: 3300000,
      varianceRupiah: -100000,
    ),
  ],
  stockItems: [],
);

const _budgetArgs = BudgetActualArgs(
  plotId: 'p1',
  plotName: 'Kebun A',
  year: 2026,
  actorAccountId: 'owner-1',
  deviceCode: 'dev',
);

PlotTool _tool(
  ToolCondition condition, {
  String id = 't1',
  String? replacesId,
}) => PlotTool(
  id: id,
  plotId: 'p1',
  tenancyId: 'g1',
  name: 'Mesin semprot',
  condition: condition,
  replacesId: replacesId,
  createdAt: '2025-12-01T00:00:00Z',
);

AddExpenseArgs _args({required bool isOwner}) => AddExpenseArgs(
  plotId: 'p1',
  tenancyId: 'g1',
  plotShareOwnerBp: 5000,
  isOwner: isOwner,
  actorAccountId: isOwner ? 'owner-1' : 'worker-1',
  deviceCode: 'dev',
);

ExpensesScreen _list({required bool isOwner}) => ExpensesScreen(
  args: ExpensesScreenArgs(
    plotId: 'p1',
    tenancyId: 'g1',
    plotName: 'Kebun A',
    plotShareOwnerBp: 5000,
    isOwner: isOwner,
    actorAccountId: isOwner ? 'owner-1' : 'worker-1',
    deviceCode: 'dev',
  ),
);

void main() {
  late _Expenses expenses;
  late _Controls controls;
  late List<Override> overrides;

  setUp(() {
    expenses = _Expenses();
    controls = _Controls();
    overrides = [
      expenseRepositoryProvider.overrideWithValue(expenses),
      expenseControlsRepositoryProvider.overrideWithValue(controls),
      plotRepositoryProvider.overrideWithValue(_Plots()),
    ];
  });

  Future<ScreenHarness> open(WidgetTester tester, Widget screen) async {
    final h = ScreenHarness(tester);
    await h.open(screen, overrides: overrides);
    return h;
  }

  group('Catat biaya', () {
    testWidgets('tiga langkah, dan pemilik bisa bayar toko langsung', (
      tester,
    ) async {
      final h = await open(tester, AddExpenseScreen(args: _args(isOwner: true)));
      expect(find.text('Beli apa?'), findsOneWidget);
      await h.tap('expense_category_pupuk');
      expect(find.text('Berapa rupiah?'), findsOneWidget);
      await h.type('expense_amount_field', '1.000.000');
      await h.tap('expense_next_button');
      expect(find.text('Saya bayar toko langsung'), findsOneWidget);
      expect(find.textContaining('Anda menanggung Rp1.000.000'), findsOneWidget);

      await h.tap('expense_more_button');
      await h.tap('expense_bear_agreedSplit');
      expect(
        find.text('Anda menanggung Rp500.000, penggarap Rp500.000.'),
        findsOneWidget,
      );
      await h.tap('expense_save_button');

      final saved = expenses.only(#recordExpense);
      expect(saved[#category], 'Pupuk');
      expect(saved[#amountRupiah], 1000000);
      expect(saved[#ownerPortionBp], 5000);
      expect(saved[#paidBy], ExpensePayer.owner);
      expect(saved[#payDateYmd], '2026-07-15');
      expect(find.text('halaman awal'), findsOneWidget);
    });

    testWidgets('tombol kembali membawa ke langkah sebelumnya', (tester) async {
      final h = await open(tester, AddExpenseScreen(args: _args(isOwner: true)));
      await h.tap('expense_category_obat');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Beli apa?'), findsOneWidget);
    });

    testWidgets('gagal menyimpan memberi pesan yang bisa dimengerti', (
      tester,
    ) async {
      expenses.fail = true;
      final h = await open(tester, AddExpenseScreen(args: _args(isOwner: true)));
      await h.tap('expense_category_pupuk');
      await h.type('expense_amount_field', '5000');
      await h.tap('expense_next_button');
      await h.tap('expense_save_button');
      expect(h.error, 'Belum tersimpan. Coba sekali lagi.');
      expect(find.textContaining('locked'), findsNothing);
    });

    testWidgets('satu nota dibagi ke dua kebun menurut luas', (tester) async {
      final h = await open(tester, AddExpenseScreen(args: _args(isOwner: true)));
      await h.tap('expense_category_pupuk');
      await h.type('expense_amount_field', '900000');
      await h.tap('expense_next_button');
      await h.tap('expense_more_button');
      await h.tap('expense_split_button');
      await h.tap('expense_split_plot_p2');
      await h.type('expense_split_amount_p2', '1');
      await h.tap('expense_save_button');
      expect(h.error, 'Jumlah semua kebun harus Rp900.000.');
      await h.type('expense_split_amount_p2', '300000');
      await h.tap('expense_save_button');
      final shares =
          expenses.only(#recordSplitExpense)[#shares] as List<ExpensePlotShare>;
      expect(
        [for (final s in shares) (s.plotId, s.amountRupiah)],
        [('p1', 600000), ('p2', 300000)],
      );
    });

    testWidgets('penggarap di atas batas diarahkan minta izin', (tester) async {
      controls.limit = 300000;
      final h = await open(
        tester,
        AddExpenseScreen(args: _args(isOwner: false)),
      );
      await h.tap('expense_category_pupuk');
      await h.type('expense_amount_field', '800000');
      await h.tap('expense_next_button');
      expect(find.byKey(const Key('expense_limit_notice')), findsOneWidget);
      await h.tap('expense_save_button');
      expect(h.error, contains('Minta izin dulu'));
      expect(expenses.calls, isEmpty);

      await h.type('expense_urgent_reason_field', 'Hama menyebar');
      await h.tap('expense_save_button');
      expect(expenses.only(#recordExpense)[#urgentReason], 'Hama menyebar');
    });
  });

  group('Izin belanja dan barang datang', () {
    testWidgets('permintaan izin wajib berfoto dari kamera', (tester) async {
      final h = await open(
        tester,
        RequestSpendingScreen(
          args: _args(isOwner: false),
          initialCategory: 'Obat',
          initialAmountRupiah: 800000,
        ),
      );
      await h.tap('request_spending_send');
      expect(h.error, 'Foto keadaannya belum diambil.');
      await h.tap('request_spending_photo');
      expect(h.picker.fromCameraCalls, [true]);
      await h.tap('request_spending_send');
      final sent = controls.only(#requestSpending);
      expect(sent[#estimateRupiah], 800000);
      expect(sent[#photoPath], '/photos/1.jpg');
    });

    testWidgets('pemilik mengizinkan, atau menolak dengan alasan', (
      tester,
    ) async {
      expenses.expenses = [_expense(payDateYmd: null)];
      final h = await open(tester, _list(isOwner: true));
      expect(find.text('Menunggu jawaban Anda'), findsOneWidget);
      expect(find.byKey(const Key('approve_expense_e1')), findsNothing);
      await h.tap('deny_spending_e1');
      await h.tap('ask_text_submit');
      expect(find.text('Alasannya belum diisi.'), findsOneWidget);
      await h.type('deny_spending_reason_field', 'Tunggu dulu');
      await h.tap('ask_text_submit');
      expect(controls.only(#answerSpending)[#denyReason], 'Tunggu dulu');

      controls.calls.clear();
      await h.tap('allow_spending_e1');
      expect(controls.only(#answerSpending)[#denyReason], isNull);
    });

    testWidgets('penggarap mengisi nota setelah diizinkan', (tester) async {
      expenses.expenses = [
        _expense(payDateYmd: null, permissionGrantedAt: '2026-07-11T00:00:00Z'),
      ];
      final h = await open(tester, _list(isOwner: false));
      await h.tap('complete_spending_e1');
      expect(find.byKey(const Key('complete_spending_reason')), findsNothing);
      await h.type('complete_spending_amount', '750000');
      await h.tap('complete_spending_save');
      expect(h.error, 'Foto nota belum diambil.');
      await h.tap('complete_spending_photo');
      await h.tap('complete_spending_save');
      expect(controls.only(#completeSpending)[#amountRupiah], 750000);
    });

    testWidgets('barang datang kurang dicatat jumlahnya (K10)', (tester) async {
      expenses.expenses = [_expense(quantity: 10)];
      final h = await open(tester, _list(isOwner: false));
      await h.tap('goods_arrived_e1');
      expect(find.text('Apakah 10 karung datang semua?'), findsOneWidget);
      await h.tap('goods_arrived_photo');
      await h.tap('goods_mismatch_switch');
      await h.tap('goods_arrived_save');
      expect(h.error, 'Jumlah yang datang belum diisi.');
      await h.type('goods_arrived_quantity', '8');
      await h.tap('goods_arrived_save');
      expect(controls.only(#confirmGoodsArrived)[#arrivedQuantity], 8);
    });
  });

  group('Daftar biaya', () {
    testWidgets('pembagian dan pertanyaan tertulis sebelum disetujui', (
      tester,
    ) async {
      expenses.expenses = [
        _expense(id: 'lama', approvedAt: '2026-07-10T04:00:00Z'),
        _expense(
          questions: const [
            ExpenseQuestion(
              type: 'biaya_sudah_dipotong',
              message: 'Ongkos ini sudah dipotong di nota?',
            ),
          ],
        ),
      ];
      final h = await open(tester, _list(isOwner: true));
      expect(
        find.text('Anda menanggung Rp500.000, penggarap Rp500.000.'),
        findsNWidgets(2),
      );
      expect(find.text('Ongkos ini sudah dipotong di nota?'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byKey(const Key('expense_card_e1'))).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const Key('expense_card_lama'))).dy,
        ),
      );
      await h.tap('approve_expense_e1');
      expect(expenses.only(#approveExpense)[#expenseId], 'e1');
    });

    testWidgets('pemilik membatalkan biaya yang sudah disetujui', (
      tester,
    ) async {
      controls.workers = const [DailyWorkerInput(name: 'Joko', workDays: 2)];
      final h = await open(
        tester,
        ExpenseDetailScreen(
          args: _args(isOwner: true),
          expense: _expense(approvedAt: '2026-07-10T04:00:00Z'),
        ),
      );
      expect(find.text('Joko, 2 hari'), findsOneWidget);
      await h.tap('cancel_expense_button');
      await h.type('cancel_expense_reason_field', 'Salah kebun');
      await h.tap('ask_text_submit');
      expect(expenses.only(#cancelApprovedExpense)[#reason], 'Salah kebun');
    });

    testWidgets('pemilik menyetujui dengan pembagian lain', (tester) async {
      final h = await open(
        tester,
        ExpenseDetailScreen(args: _args(isOwner: true), expense: _expense()),
      );
      await h.tap('approve_other_share_button');
      await h.tap('expense_share_choice_10000');
      expect(expenses.only(#approveExpense)[#overrideOwnerPortionBp], 10000);
    });

    testWidgets('penggarap tidak melihat tombol pemilik di rincian', (
      tester,
    ) async {
      await open(
        tester,
        ExpenseDetailScreen(
          args: _args(isOwner: false),
          expense: _expense(approvedAt: '2026-07-10T04:00:00Z'),
        ),
      );
      expect(find.byKey(const Key('cancel_expense_button')), findsNothing);
    });
  });

  group('Upah dan tarif', () {
    testWidgets('tarif terisi sendiri dan hitungannya tampil (K7)', (
      tester,
    ) async {
      controls.rates = [_rate];
      final h = await open(tester, RecordWageScreen(args: _args(isOwner: false)));
      await h.tap('wage_rate_r1');
      await h.type('wage_work_amount', '1250');
      await h.tap('wage_amount_next');
      expect(find.text('Menurut hasil kerja: Rp312.500'), findsOneWidget);
      expect(find.byKey(const Key('wage_above_note')), findsNothing);
      await h.type('wage_billed', '400000');
      expect(find.byKey(const Key('wage_above_note')), findsOneWidget);
      await h.tap('wage_save');
      final saved = controls.only(#recordWage);
      expect(saved[#workAmount], 1250000);
      expect(saved[#unitPriceRupiah], 250);
      expect(saved[#billedRupiah], 400000);
    });

    testWidgets('upah harian meminta nama, hari, dan foto (K11)', (
      tester,
    ) async {
      final h = await open(tester, RecordWageScreen(args: _args(isOwner: true)));
      await h.type('wage_name_field', 'Tebas');
      await h.tap('wage_work_next');
      await h.type('wage_price', '120000');
      await h.type('wage_worker_name_0', 'Joko');
      await h.type('wage_worker_days_0', '4');
      await h.tap('wage_add_worker');
      await h.type('wage_worker_days_1', '2');
      await h.tap('wage_amount_next');
      expect(h.error, 'Isi nama dan jumlah hari tiap orang.');
      await h.type('wage_worker_name_1', 'Siti');
      await h.tap('wage_amount_next');
      expect(find.text('Menurut hasil kerja: Rp720.000'), findsOneWidget);
      await h.tap('wage_save');
      expect(h.error, 'Foto saat bekerja belum diambil.');
      await h.tap('wage_photo');
      await h.tap('wage_save');
      final saved = controls.only(#recordWage);
      expect(saved[#workAmount], 6);
      expect((saved[#workers] as List).length, 2);
    });

    testWidgets('pemilik mengatur batas dan tarif', (tester) async {
      controls.limit = 300000;
      final h = await open(tester, WorkRatesScreen(args: _args(isOwner: true)));
      expect(find.text('Belanja di atas Rp300.000 perlu izin dulu.'), findsOne);
      await h.tap('change_spending_limit_button');
      await h.type('spending_limit_field', '500000');
      await h.tap('ask_text_submit');
      expect(controls.only(#setSpendingLimit)[#limitRupiah], 500000);

      await h.tap('add_work_rate_button');
      await h.type('work_rate_name_field', 'Piringan');
      await h.tap('save_work_rate_button');
      expect(h.error, 'Harganya belum diisi.');
      await h.type('work_rate_price_field', '350000');
      await h.tap('save_work_rate_button');
      expect(controls.only(#saveWorkRate)[#unitPriceRupiah], 350000);
    });

    testWidgets('penggarap hanya menyetujui tarif', (tester) async {
      controls.rates = [_rate];
      final h = await open(tester, WorkRatesScreen(args: _args(isOwner: false)));
      expect(find.byKey(const Key('add_work_rate_button')), findsNothing);
      expect(
        find.byKey(const Key('change_spending_limit_button')),
        findsNothing,
      );
      await h.tap('agree_work_rate_r1');
      expect(controls.only(#approveWorkRateAsWorker)[#rateId], 'r1');
    });
  });

  group('Daftar alat', () {
    testWidgets('alat rusak perlu foto, alat hilang tidak', (tester) async {
      controls.tools = [_tool(ToolCondition.present)];
      final h = await open(tester, ToolsScreen(args: _args(isOwner: false)));
      expect(find.byKey(const Key('tools_due_note')), findsOneWidget);
      expect(find.byKey(const Key('add_tool_button')), findsNothing);
      await h.tap('check_tool_t1');
      await h.tap('tool_condition_choice_rusak');
      await h.tap('save_tool_check_button');
      expect(h.error, 'Foto alat belum diambil.');
      await h.tap('tool_condition_choice_hilang');
      await h.tap('save_tool_check_button');
      expect(controls.only(#checkTool)[#condition], ToolCondition.lost);
    });

    testWidgets('pengganti menunjuk ke alat lama dan biayanya', (tester) async {
      controls.tools = [_tool(ToolCondition.lost)];
      expenses.expenses = [
        PlotExpense(
          id: 'beli',
          plotId: 'p1',
          category: 'Alat',
          amountRupiah: 700000,
          ownerPortionBp: 10000,
          paidBy: ExpensePayer.owner,
          payDateYmd: '2026-07-12',
          group: ExpenseGroup.operational,
          createdAt: '2026-07-12T00:00:00Z',
          createdBy: 'owner-1',
        ),
      ];
      final h = await open(tester, ToolsScreen(args: _args(isOwner: true)));
      await h.tap('replace_tool_t1');
      await h.tap('tool_purchase_beli');
      await h.tap('save_tool_button');
      final saved = controls.only(#addTool);
      expect(saved[#replacesId], 't1');
      expect(saved[#expenseId], 'beli');
    });

    testWidgets('alat yang sudah diganti tidak diganti dua kali', (
      tester,
    ) async {
      controls.tools = [
        _tool(ToolCondition.lost),
        _tool(ToolCondition.present, id: 't2', replacesId: 't1'),
      ];
      await open(tester, ToolsScreen(args: _args(isOwner: true)));
      expect(find.byKey(const Key('replace_tool_t1')), findsNothing);
      expect(find.text('Pengganti Mesin semprot yang lama'), findsOneWidget);
    });
  });

  testWidgets('anggaran: satu kalimat dan bisa diubah', (tester) async {
    final h = await open(tester, const BudgetActualScreen(args: _budgetArgs));
    expect(
      find.text('Sudah terpakai Rp5.050.000 dari Rp5.200.000.'),
      findsOneWidget,
    );
    await h.tap('budget_category_Pupuk');
    await h.type('budget_amount_field', '4000000');
    await h.tap('save_budget_button');
    final saved = expenses.only(#saveAnnualBudget);
    expect(saved[#category], 'Pupuk');
    expect(saved[#budgetRupiah], 4000000);
  });

  testWidgets('semua layar muat di HP 360 dp dengan huruf besar', (
    tester,
  ) async {
    controls
      ..limit = 300000
      ..rates = [_rate]
      ..tools = [_tool(ToolCondition.present), _tool(ToolCondition.lost, id: 'b')];
    expenses.expenses = [
      _expense(quantity: 10),
      _expense(id: 'e2', payDateYmd: null),
    ];
    final h = ScreenHarness(tester);
    for (final screen in <Widget Function()>[
      () => _list(isOwner: true),
      () => _list(isOwner: false),
      () => AddExpenseScreen(args: _args(isOwner: true)),
      () => RequestSpendingScreen(args: _args(isOwner: false)),
      () => CompleteSpendingScreen(
        args: _args(isOwner: false),
        expense: _expense(payDateYmd: null),
      ),
      () => GoodsArrivedScreen(
        args: _args(isOwner: false),
        expense: _expense(quantity: 10),
      ),
      () => RecordWageScreen(args: _args(isOwner: true)),
      () => WorkRatesScreen(args: _args(isOwner: true)),
      () => AddWorkRateScreen(args: _args(isOwner: true)),
      () => ToolsScreen(args: _args(isOwner: true)),
      () => AddToolScreen(args: _args(isOwner: true)),
      () => ExpenseDetailScreen(
        args: _args(isOwner: true),
        expense: _expense(quantity: 10),
      ),
      () => const BudgetActualScreen(args: _budgetArgs),
      () => const SetBudgetScreen(args: _budgetArgs),
    ]) {
      await h.expectFits(screen, overrides: overrides);
    }
  });
}

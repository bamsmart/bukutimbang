import 'package:bukutimbang/features/garden/ui/record_harvest_screen.dart';
import 'package:bukutimbang/features/plot_points/data/plot_point_repository.dart';
import 'package:bukutimbang/features/plot_points/domain/plot_point_models.dart';
import 'package:bukutimbang/features/plot_points/ui/compare_point_photo_screen.dart';
import 'package:bukutimbang/features/plot_points/ui/plot_points_screen.dart';
import 'package:bukutimbang/features/plot_points/ui/point_photo_screen.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/cost_screen_harness.dart';

class _Points implements PlotPointRepository {
  List<PlotPoint> points = [];
  List<PointCheck> checks = [];
  final List<(Symbol, Map<Symbol, dynamic>)> calls = [];

  Map<Symbol, dynamic> only(Symbol method) =>
      calls.singleWhere((c) => c.$1 == method).$2;

  @override
  Future<List<PlotPoint>> listPoints(String plotId) async => points;
  @override
  Future<List<PointCheck>> listChecks(
    String tenancyId, {
    bool onlyOpen = false,
  }) async => checks;

  Future<T> _save<T>(Invocation i, T value) async {
    calls.add((i.memberName, i.namedArguments));
    return value;
  }

  @override
  dynamic noSuchMethod(Invocation i) => switch (i.memberName) {
    #addPoint => _save(i, _point(1)),
    #answerWithPhoto => _save(i, false),
    #answerUnreachable || #review || #deactivatePoint => _save<void>(i, null),
    _ => super.noSuchMethod(i),
  };
}

class _Location implements OneShotLocationProvider {
  @override
  Future<OneShotLocationReading> readOnce() async =>
      const OneShotLocationReading(lat: -1.5, lng: 103.5, accuracyMeters: 20);
}

PlotPoint _point(int number, {bool needsNewBoard = false}) => PlotPoint(
  id: 'pt$number',
  plotId: 'p1',
  number: number,
  isActive: true,
  needsNewBoard: needsNewBoard,
);

PointCheck _check(
  String id,
  int number, {
  String deadlineAt = '2026-07-17T03:00:00Z',
  String? takenAt,
  String? previous,
  PointProblem? problem,
}) => PointCheck(
  id: id,
  plotId: 'p1',
  tenancyId: 'g1',
  pointId: 'pt$number',
  pointNumber: number,
  requestedAt: '2026-07-14T03:00:00Z',
  deadlineAt: deadlineAt,
  takenAt: takenAt,
  photoPath: takenAt == null ? null : '/baru.jpg',
  previousPhotoPath: previous,
  previousTakenAt: previous == null ? null : '2026-06-10T03:00:00Z',
  problem: problem,
);

PlotPointsArgs _args({required bool isOwner}) => PlotPointsArgs(
  plotId: 'p1',
  plotName: 'Kebun A',
  tenancyId: 'g1',
  isOwner: isOwner,
  actorAccountId: isOwner ? 'owner-1' : 'worker-1',
  deviceCode: 'dev',
);

void main() {
  late _Points repo;
  late List<Override> overrides;

  setUp(() {
    repo = _Points();
    overrides = [
      plotPointRepositoryProvider.overrideWithValue(repo),
      oneShotLocationProvider.overrideWithValue(_Location()),
    ];
  });

  Future<ScreenHarness> open(WidgetTester tester, Widget screen) async {
    final h = ScreenHarness(tester);
    await h.open(screen, overrides: overrides);
    return h;
  }

  testWidgets('penggarap memotret titik dengan nomor besar, hanya kamera', (
    tester,
  ) async {
    repo.checks = [_check('c1', 4)];
    final h = await open(tester, PlotPointsScreen(args: _args(isOwner: false)));
    expect(find.byKey(const Key('add_point_button')), findsNothing);
    await h.tap('open_check_c1');
    final number = tester.widget<Text>(
      find.byKey(const Key('point_big_number')),
    );
    expect(number.data, '4');
    expect(number.style!.fontSize, greaterThanOrEqualTo(72));
    expect(find.textContaining('aleri'), findsNothing);
    await h.tap('send_point_photo_button');
    expect(h.error, 'Foto titik belum diambil.');
    await h.tap('point_photo_button');
    expect(h.picker.fromCameraCalls, [true]);
    await h.tap('send_point_photo_button');
    final sent = repo.only(#answerWithPhoto);
    expect(sent[#photoPath], '/photos/1.jpg');
    expect(sent[#accuracyMeters], 20);
    expect(sent[#boardMissing], isFalse);
  });

  testWidgets('papan hilang tetap difoto pohonnya', (tester) async {
    final h = await open(
      tester,
      PointPhotoScreen(args: _args(isOwner: false), check: _check('c1', 4)),
    );
    await h.tap('point_board_missing_switch');
    await h.tap('send_point_photo_button');
    expect(h.error, 'Foto pohonnya belum diambil.');
    await h.tap('point_photo_button');
    await h.tap('send_point_photo_button');
    expect(repo.only(#answerWithPhoto)[#boardMissing], isTrue);
  });

  testWidgets('titik terendam dijawab tanpa foto', (tester) async {
    final h = await open(
      tester,
      PointPhotoScreen(args: _args(isOwner: false), check: _check('c1', 4)),
    );
    await h.tap('point_cannot_reach_button');
    await h.tap('point_problem_terendam');
    expect(repo.only(#answerUnreachable)[#problem], PointProblem.flooded);
  });

  testWidgets('pemilik melihat foto, titik terlewat, dan papan hilang', (
    tester,
  ) async {
    repo
      ..points = [_point(1), _point(2, needsNewBoard: true)]
      ..checks = [
        _check('baru', 1, takenAt: '2026-07-14T05:00:00Z'),
        _check('lewat', 2, deadlineAt: '2026-07-01T03:00:00Z'),
        _check('banjir', 3, problem: PointProblem.flooded),
      ];
    await open(tester, PlotPointsScreen(args: _args(isOwner: true)));
    expect(find.byKey(const Key('compare_check_baru')), findsOneWidget);
    expect(find.byKey(const Key('missed_check_lewat')), findsOneWidget);
    expect(find.byKey(const Key('open_check_lewat')), findsNothing);
    expect(find.byKey(const Key('unreachable_check_banjir')), findsOneWidget);
    expect(find.byKey(const Key('point_needs_board_pt2')), findsOneWidget);
    expect(find.byKey(const Key('points_suggestion')), findsOneWidget);
  });

  testWidgets('foto pertama, lalu Baik', (tester) async {
    final h = await open(
      tester,
      ComparePointPhotoScreen(
        args: _args(isOwner: true),
        check: _check('c1', 1, takenAt: '2026-07-14T05:00:00Z'),
      ),
    );
    expect(find.byKey(const Key('point_first_photo')), findsOneWidget);
    expect(find.byKey(const Key('point_old_photo')), findsNothing);
    expect(find.textContaining('terbukti'), findsNothing);
    await h.tap('point_good_button');
    expect(repo.only(#review)[#question], isNull);
  });

  testWidgets('foto lama tampil di samping yang baru, lalu Tanyakan', (
    tester,
  ) async {
    final h = await open(
      tester,
      ComparePointPhotoScreen(
        args: _args(isOwner: true),
        check: _check(
          'c1',
          1,
          takenAt: '2026-07-14T05:00:00Z',
          previous: '/lama.jpg',
        ),
      ),
    );
    expect(find.byKey(const Key('point_new_photo')), findsOneWidget);
    expect(find.byKey(const Key('point_old_photo')), findsOneWidget);
    expect(find.text('Foto sebelumnya, 10 Juni 2026'), findsOneWidget);
    await h.tap('point_ask_button');
    await h.type('point_question_field', 'Kenapa rumputnya tinggi?');
    await h.tap('ask_text_submit');
    expect(repo.only(#review)[#question], 'Kenapa rumputnya tinggi?');
  });

  testWidgets('pemilik menambah titik dengan nomor dan lokasi', (tester) async {
    repo.points = [_point(1), _point(2)];
    final h = await open(tester, PlotPointsScreen(args: _args(isOwner: true)));
    await h.tap('add_point_button');
    await h.type('point_number_field', '2');
    await h.tap('save_point_button');
    expect(h.error, 'Nomor 2 sudah dipakai. Pilih nomor lain.');
    await h.type('point_number_field', '3');
    await h.tap('save_point_button');
    final saved = repo.only(#addPoint);
    expect(saved[#number], 3);
    expect(saved[#lat], -1.5);
  });

  testWidgets('semua layar muat di HP 360 dp dengan huruf besar', (
    tester,
  ) async {
    repo
      ..points = [_point(1, needsNewBoard: true)]
      ..checks = [
        _check('c1', 1),
        _check('c2', 2, takenAt: '2026-07-14T05:00:00Z', previous: '/l.jpg'),
        _check('c3', 3, deadlineAt: '2026-07-01T03:00:00Z'),
      ];
    final h = ScreenHarness(tester);
    for (final screen in <Widget Function()>[
      () => PlotPointsScreen(args: _args(isOwner: true)),
      () => PlotPointsScreen(args: _args(isOwner: false)),
      () => AddPointScreen(args: _args(isOwner: true), suggestedNumber: 1),
      () => PointPhotoScreen(
        args: _args(isOwner: false),
        check: _check('c1', 12),
      ),
      () => ComparePointPhotoScreen(
        args: _args(isOwner: true),
        check: repo.checks[1],
      ),
    ]) {
      await h.expectFits(screen, overrides: overrides);
    }
  });
}

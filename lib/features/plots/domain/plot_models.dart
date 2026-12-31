import 'package:bukutimbang/core/money/money.dart';

/// Standard owner share presets in basis points (`UC-15`, Kampar research).
const int sharePresetHalfBp = 5000; // Bagi dua (1/2)
const int sharePresetThirdBp = 3333; // Bagi tiga (1/3, exact division by 3)
const int sharePresetQuarterBp = 2500; // Bagi empat (1/4)
const int sharePresetTwoFifthsBp = 4000; // Bagi lima (2/5)
const int shareFullOwnerBp = 10000; // 100% owner (self-worked or wage mode)

/// Default monitoring thresholds recommended in `UC-15`.
const int defaultMaxIdleDays = 14;
const int defaultMaxRemitDays = 3;

enum PlotCommodity {
  rubber('karet'),
  oilPalm('sawit');

  final String dbValue;
  const PlotCommodity(this.dbValue);

  static PlotCommodity fromDbValue(String value) => switch (value) {
    'sawit' => PlotCommodity.oilPalm,
    _ => PlotCommodity.rubber,
  };
}

enum PlotStatus {
  active('aktif'),
  resting('istirahat'),
  closed('berhenti'),
  transferred('pindah_pemilik');

  final String dbValue;
  const PlotStatus(this.dbValue);

  static PlotStatus fromDbValue(String value) => switch (value) {
    'istirahat' => PlotStatus.resting,
    'berhenti' => PlotStatus.closed,
    'pindah_pemilik' => PlotStatus.transferred,
    _ => PlotStatus.active,
  };
}

enum WageMode {
  shareCrop('bagi_hasil'),
  wage('upah');

  final String dbValue;
  const WageMode(this.dbValue);

  static WageMode fromDbValue(String value) => switch (value) {
    'upah' => WageMode.wage,
    _ => WageMode.shareCrop,
  };
}

enum SharePaymentMethod {
  viaWorker('lewat_penggarap'),
  separate('terpisah');

  final String dbValue;
  const SharePaymentMethod(this.dbValue);

  static SharePaymentMethod fromDbValue(String value) => switch (value) {
    'terpisah' => SharePaymentMethod.separate,
    _ => SharePaymentMethod.viaWorker,
  };
}

enum TenancyStatus {
  waiting('menunggu'),
  active('aktif'),
  settling('penyelesaian'),
  disputed('belum_sepakat'),
  finished('selesai');

  final String dbValue;
  const TenancyStatus(this.dbValue);

  static TenancyStatus fromDbValue(String value) => switch (value) {
    'menunggu' => TenancyStatus.waiting,
    'penyelesaian' => TenancyStatus.settling,
    'belum_sepakat' => TenancyStatus.disputed,
    'selesai' => TenancyStatus.finished,
    _ => TenancyStatus.active,
  };
}

enum AgreementMethod {
  app('aplikasi'),
  paper('kertas');

  final String dbValue;
  const AgreementMethod(this.dbValue);

  static AgreementMethod? fromDbValue(String? value) => switch (value) {
    'aplikasi' => AgreementMethod.app,
    'kertas' => AgreementMethod.paper,
    _ => null,
  };
}

/// Registration mode chosen in step 2 of `UC-15`.
enum WorkerSetupMode {
  withApp,
  self,
  noPhone,
}

/// Parses a hectare text input (e.g. `"2"`, `"1,5"`, `"0.25"`) into integer m²
/// (`1 ha = 10.000 m²`) without using `double` (`UC-15`, K1).
///
/// Returns `null` if invalid or `<= 0`.
int? parseHectaresToM2(String raw) {
  final cleaned = raw.trim().replaceAll(',', '.');
  if (cleaned.isEmpty) return null;
  final match = RegExp(r'^(\d+)(?:\.(\d{1,4}))?$').firstMatch(cleaned);
  if (match == null) return null;

  final whole = int.parse(match.group(1)!);
  final fracRaw = (match.group(2) ?? '').padRight(4, '0');
  final frac = int.parse(fracRaw);
  final m2 = whole * 10000 + frac;
  return m2 > 0 ? m2 : null;
}

/// Formats integer m² into concise Indonesian hectares text (e.g. `20000` ->
/// `"2 ha"`, `15000` -> `"1,5 ha"`).
String formatM2AsHectares(int areaM2) {
  final whole = areaM2 ~/ 10000;
  final frac = areaM2 % 10000;
  if (frac == 0) return '$whole ha';
  final fracText = frac
      .toString()
      .padLeft(4, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '$whole,$fracText ha';
}

/// Parses a percentage text (`0`..`100`, up to 2 decimal places, comma or dot)
/// into integer basis points (`0`..`10000`) without using `double` (`UC-15`).
///
/// Returns `null` if invalid or out of `0..10000`.
int? parsePercentToBp(String raw) {
  final cleaned = raw.trim().replaceAll('%', '').replaceAll(',', '.');
  if (cleaned.isEmpty) return null;
  final match = RegExp(r'^(\d{1,3})(?:\.(\d{1,2}))?$').firstMatch(cleaned);
  if (match == null) return null;

  final whole = int.parse(match.group(1)!);
  final fracRaw = (match.group(2) ?? '').padRight(2, '0');
  final frac = int.parse(fracRaw);
  final bp = whole * 100 + frac;
  if (bp < 0 || bp > 10000) return null;
  return bp;
}

/// Formats basis points into readable Indonesian percentage (`3333` -> `"1/3 (33,33%)"`,
/// `5000` -> `"50%"`).
String formatShareBp(int bp) {
  if (bp == sharePresetThirdBp) return '1/3 (33,33%)';
  if (bp == 6667) return '2/3 (66,67%)';
  final whole = bp ~/ 100;
  final frac = bp % 100;
  if (frac == 0) return '$whole%';
  final fracText = frac
      .toString()
      .padLeft(2, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return '$whole,$fracText%';
}

/// Result of R4 share split (`docs/skema-data.md`, `R4_bagi_hasil`).
class ShareSplitResult {
  final int ownerShareRupiah;
  final int workerShareRupiah;

  const ShareSplitResult({
    required this.ownerShareRupiah,
    required this.workerShareRupiah,
  });
}

/// Formula **R4** (`docs/skema-data.md` & `docs/contoh-hitungan.json#R4_bagi_hasil`):
/// - `bagian_pemilik_bp == 3333`: exact 1/3 -> `roundHalfUp(valueRupiah, 3)`
/// - `bagian_pemilik_bp == 6667`: exact 2/3 -> `roundHalfUp(valueRupiah * 2, 3)`
/// - otherwise: `roundHalfUp(valueRupiah * ownerShareBp, 10000)`
/// - `bagian_penggarap = valueRupiah - bagian_pemilik`
///
/// For self-worked plots (`K4`) and wage mode (`K8`), `ownerShareBp == 10000`
/// yields `ownerShareRupiah == valueRupiah` and `workerShareRupiah == 0`.
ShareSplitResult calculateShareSplit({
  required int valueRupiah,
  required int ownerShareBp,
}) {
  if (ownerShareBp < 0 || ownerShareBp > 10000) {
    throw RangeError.range(ownerShareBp, 0, 10000, 'ownerShareBp');
  }
  final int ownerShare;
  if (ownerShareBp == 3333) {
    ownerShare = roundHalfUp(valueRupiah, 3);
  } else if (ownerShareBp == 6667) {
    ownerShare = roundHalfUp(valueRupiah * 2, 3);
  } else {
    ownerShare = roundHalfUp(valueRupiah * ownerShareBp, 10000);
  }
  return ShareSplitResult(
    ownerShareRupiah: ownerShare,
    workerShareRupiah: valueRupiah - ownerShare,
  );
}

class Plot {
  final String id;
  final String ownerAccountId;
  final String name;
  final PlotCommodity commodity;
  final int areaM2;
  final int? plantingYear;
  final bool alreadyProducing;
  final int maxIdleDays;
  final int maxRemitDays;
  final PlotStatus status;
  final String? restingUntilYmd;
  final double? lat;
  final double? lng;
  final double? collectionLat;
  final double? collectionLng;
  final String createdAt;

  const Plot({
    required this.id,
    required this.ownerAccountId,
    required this.name,
    required this.commodity,
    required this.areaM2,
    this.plantingYear,
    required this.alreadyProducing,
    required this.maxIdleDays,
    required this.maxRemitDays,
    required this.status,
    this.restingUntilYmd,
    this.lat,
    this.lng,
    this.collectionLat,
    this.collectionLng,
    required this.createdAt,
  });
}

class Tenancy {
  final String id;
  final String plotId;
  final String? workerAccountId;
  final String workerName;
  final int? areaM2;
  final WageMode wageMode;
  final SharePaymentMethod paymentMethod;
  final int? maxCashAdvanceRupiah;
  final String startDateYmd;
  final String? stopRequestedAt;
  final String? stopDateYmd;
  final TenancyStatus status;
  final String? stopReason;
  final String createdAt;

  const Tenancy({
    required this.id,
    required this.plotId,
    this.workerAccountId,
    required this.workerName,
    this.areaM2,
    required this.wageMode,
    required this.paymentMethod,
    this.maxCashAdvanceRupiah,
    required this.startDateYmd,
    this.stopRequestedAt,
    this.stopDateYmd,
    required this.status,
    this.stopReason,
    required this.createdAt,
  });

  bool get isSelfWorked =>
      status == TenancyStatus.active &&
      wageMode == WageMode.shareCrop &&
      workerAccountId != null;

  bool get isWithoutPhone =>
      status == TenancyStatus.active && workerAccountId == null;
}

class ShareRule {
  final String id;
  final String plotId;
  final String tenancyId;
  final int ownerShareBp;
  final String effectiveFromYmd;
  final String? ownerApprovedAt;
  final String? workerApprovedAt;
  final AgreementMethod? workerAgreementMethod;
  final String? agreementPhotoPath;
  final String createdAt;

  const ShareRule({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.ownerShareBp,
    required this.effectiveFromYmd,
    this.ownerApprovedAt,
    this.workerApprovedAt,
    this.workerAgreementMethod,
    this.agreementPhotoPath,
    required this.createdAt,
  });

  bool get isApprovedByBoth =>
      ownerApprovedAt != null &&
      ownerApprovedAt!.isNotEmpty &&
      workerApprovedAt != null &&
      workerApprovedAt!.isNotEmpty;
}

class PlotCode {
  final String id;
  final String plotId;
  final String tenancyId;
  final String code;
  final bool active;
  final String? disabledAt;
  final String createdAt;

  const PlotCode({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.code,
    required this.active,
    this.disabledAt,
    required this.createdAt,
  });
}

/// Selects the active share rule on [targetDateYmd] (`UC-15-T1`, K3).
///
/// A rule only takes effect when BOTH owner and worker have approved it and
/// `berlaku_dari <= targetDateYmd`. Pending changes approved by only one party
/// are ignored so the previous agreed rule remains active.
ShareRule? selectActiveShareRule(
  List<ShareRule> rules, {
  required String targetDateYmd,
}) {
  final eligible = rules
      .where(
        (r) =>
            r.isApprovedByBoth &&
            r.effectiveFromYmd.compareTo(targetDateYmd) <= 0,
      )
      .toList();
  if (eligible.isEmpty) return null;
  eligible.sort((a, b) {
    final cmpDate = a.effectiveFromYmd.compareTo(b.effectiveFromYmd);
    if (cmpDate != 0) return cmpDate;
    return a.createdAt.compareTo(b.createdAt);
  });
  return eligible.last;
}

/// One recorded plot area change from `riwayat_perubahan` (`UC-15`, K9).
class AreaChangeRecord {
  final int oldAreaM2;
  final int newAreaM2;
  final String effectiveYearMonth; // YYYY-MM when the new area started applying
  final String changedAt;

  const AreaChangeRecord({
    required this.oldAreaM2,
    required this.newAreaM2,
    required this.effectiveYearMonth,
    required this.changedAt,
  });
}

/// Resolves the plot area in m² that applies to [targetYearMonth] (`YYYY-MM`)
/// so changing plot area in June never alters May's fair yield (`UC-15`, K9).
int effectiveAreaM2ForMonth({
  required int currentAreaM2,
  required List<AreaChangeRecord> areaChanges,
  required String targetYearMonth,
}) {
  if (areaChanges.isEmpty) return currentAreaM2;

  // Sort chronologically by effective month then timestamp.
  final sorted = [...areaChanges]
    ..sort((a, b) {
      final cmpMonth = a.effectiveYearMonth.compareTo(b.effectiveYearMonth);
      if (cmpMonth != 0) return cmpMonth;
      return a.changedAt.compareTo(b.changedAt);
    });

  // Walk backwards from currentAreaM2, undoing any change that became
  // effective AFTER `targetYearMonth`.
  var area = currentAreaM2;
  for (var i = sorted.length - 1; i >= 0; i--) {
    final change = sorted[i];
    if (change.effectiveYearMonth.compareTo(targetYearMonth) > 0) {
      area = change.oldAreaM2;
    }
  }
  return area;
}

/// Aggregated plot + tenancies + active rules + codes for owner display.
class PlotDetail {
  final Plot plot;
  final List<TenancyDetail> tenancies;

  const PlotDetail({
    required this.plot,
    required this.tenancies,
  });
}

class TenancyDetail {
  final Tenancy tenancy;
  final List<ShareRule> shareRules;
  final PlotCode? activeCode;
  final ShareRule? activeRule;
  final ShareRule? pendingRule;

  const TenancyDetail({
    required this.tenancy,
    required this.shareRules,
    this.activeCode,
    this.activeRule,
    this.pendingRule,
  });
}

/// Worker-side view of one tenancy + its parent plot.
class WorkerTenancyOverview {
  final Plot plot;
  final Tenancy tenancy;
  final ShareRule? activeRule;
  final ShareRule? pendingRule;
  final PlotCode? activeCode;

  const WorkerTenancyOverview({
    required this.plot,
    required this.tenancy,
    this.activeRule,
    this.pendingRule,
    this.activeCode,
  });

  /// The owner proposed a new share and the worker has not answered (`K3`).
  bool get hasShareRuleToAnswer =>
      tenancy.status == TenancyStatus.active &&
      pendingRule != null &&
      pendingRule!.ownerApprovedAt != null &&
      pendingRule!.workerApprovedAt == null;
}

/// Known worker previously registered by the same owner (`UC-15`, K6).
class KnownWorkerOption {
  final String? workerAccountId;
  final String workerName;

  const KnownWorkerOption({
    this.workerAccountId,
    required this.workerName,
  });
}

/// Returned when registering a plot + initial tenancy.
class PlotRegistrationResult {
  final Plot plot;
  final Tenancy tenancy;
  final ShareRule shareRule;
  final PlotCode? plotCode;
  final String? inviteRawToken;
  final String? inviteUrl;

  const PlotRegistrationResult({
    required this.plot,
    required this.tenancy,
    required this.shareRule,
    this.plotCode,
    this.inviteRawToken,
    this.inviteUrl,
  });
}

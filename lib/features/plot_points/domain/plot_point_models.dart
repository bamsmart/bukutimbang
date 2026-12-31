import 'package:bukutimbang/features/garden/domain/harvest_models.dart';

/// `UC-36`: distance from the point, after subtracting GPS accuracy, above
/// which the photo becomes a question. A first proposal, to be tuned in the
/// field.
const int kMaxDistanceFromPointMeters = 50;

/// `UC-36`: suggested minimum number of points on a plot.
const int kSuggestedPointCount = 6;

/// Whether a photo was taken too far from its point (`K3`, `K4`). Without both
/// positions nothing is asked: the board number in the photo matters more.
bool isPointPhotoTooFar({
  required double? pointLat,
  required double? pointLng,
  required double? photoLat,
  required double? photoLng,
  required double? accuracyMeters,
}) {
  if (pointLat == null ||
      pointLng == null ||
      photoLat == null ||
      photoLng == null) {
    return false;
  }
  final distance = haversineMeters(
    lat1: pointLat,
    lng1: pointLng,
    lat2: photoLat,
    lng2: photoLng,
  );
  return distance - (accuracyMeters ?? 0) > kMaxDistanceFromPointMeters;
}

/// Why a point could not be photographed normally (`cek_titik.alasan`).
enum PointProblem {
  flooded('terendam'),
  dangerous('berbahaya'),

  /// The tree is photographed instead, and the board must be put back.
  boardMissing('papan_tidak_ada');

  final String dbValue;
  const PointProblem(this.dbValue);

  static PointProblem? fromDbValue(String? raw) {
    for (final p in values) {
      if (p.dbValue == raw) return p;
    }
    return null;
  }
}

/// A numbered board on the plot (`titik_kebun`).
class PlotPoint {
  final String id;
  final String plotId;
  final int number;
  final double? lat;
  final double? lng;
  final bool isActive;

  /// The latest answer said the board is missing or unreadable.
  final bool needsNewBoard;

  const PlotPoint({
    required this.id,
    required this.plotId,
    required this.number,
    this.lat,
    this.lng,
    required this.isActive,
    this.needsNewBoard = false,
  });
}

/// One request to photograph a point (`cek_titik`). Only the server creates it.
class PointCheck {
  final String id;
  final String plotId;
  final String tenancyId;
  final String pointId;
  final int pointNumber;
  final String? activityId;
  final String requestedAt;
  final String deadlineAt;
  final String? takenAt;
  final String? photoPath;
  final PointProblem? problem;

  /// Photo of the same point from the previous request, if there is one.
  final String? previousPhotoPath;
  final String? previousTakenAt;

  /// The owner already pressed Baik or Tanyakan.
  final bool isReviewed;

  const PointCheck({
    required this.id,
    required this.plotId,
    required this.tenancyId,
    required this.pointId,
    required this.pointNumber,
    this.activityId,
    required this.requestedAt,
    required this.deadlineAt,
    this.takenAt,
    this.photoPath,
    this.problem,
    this.previousPhotoPath,
    this.previousTakenAt,
    this.isReviewed = false,
  });

  bool get isAnswered => takenAt != null || problem != null;

  bool isMissed(DateTime nowUtc) =>
      !isAnswered && nowUtc.isAfter(DateTime.parse(deadlineAt).toUtc());
}

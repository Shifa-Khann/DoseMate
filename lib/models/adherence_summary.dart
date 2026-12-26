import 'dose_occurrence.dart';

/// Immutable summary of dose counts and adherence percentages.
class AdherenceSummary {
  const AdherenceSummary({
    required this.taken,
    required this.skipped,
    required this.missed,
    required this.due,
    required this.upcoming,
  });

  factory AdherenceSummary.fromOccurrences(
    Iterable<DoseOccurrence> occurrences,
  ) {
    var taken = 0;
    var skipped = 0;
    var missed = 0;
    var due = 0;
    var upcoming = 0;

    for (final occ in occurrences) {
      switch (occ.status) {
        case DoseStatus.taken:
          taken += 1;
        case DoseStatus.skipped:
          skipped += 1;
        case DoseStatus.missed:
          missed += 1;
        case DoseStatus.due:
          due += 1;
        case DoseStatus.upcoming:
          upcoming += 1;
      }
    }

    return AdherenceSummary(
      taken: taken,
      skipped: skipped,
      missed: missed,
      due: due,
      upcoming: upcoming,
    );
  }

  final int taken;
  final int skipped;
  final int missed;
  final int due;
  final int upcoming;

  int get total => taken + skipped + missed + due + upcoming;
  int get remaining => due + upcoming;
  int get countable => taken + skipped + missed;

  /// Dashboard progress = taken / all doses (`null` when there are no doses).
  double? get progressRatio => total == 0 ? null : taken / total;

  /// Adherence = taken / (taken + skipped + missed).
  ///
  /// Returns `null` when there are no countable doses so callers show
  /// "No data" instead of `0%`.
  double? get adherenceRatio => countable == 0 ? null : taken / countable;

  int? get progressPercent =>
      progressRatio == null ? null : (progressRatio! * 100).round();

  int? get adherencePercent =>
      adherenceRatio == null ? null : (adherenceRatio! * 100).round();

  String get adherenceLabel =>
      adherencePercent == null ? 'No data' : '$adherencePercent%';

  AdherenceSummary copyWith({
    int? taken,
    int? skipped,
    int? missed,
    int? due,
    int? upcoming,
  }) {
    return AdherenceSummary(
      taken: taken ?? this.taken,
      skipped: skipped ?? this.skipped,
      missed: missed ?? this.missed,
      due: due ?? this.due,
      upcoming: upcoming ?? this.upcoming,
    );
  }
}

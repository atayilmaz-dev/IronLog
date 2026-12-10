import '../data/local/daos/workout_dao.dart';

/// Estimated one-rep max using the Epley formula: `w * (1 + reps / 30)`.
/// A single rep is already a 1RM, so it is returned unchanged.
double estimateOneRepMax(double weightKg, int reps) {
  if (weightKg <= 0 || reps <= 0) return 0;
  if (reps == 1) return weightKg;
  return weightKg * (1 + reps / 30);
}

/// One point on the progress chart.
class OneRmPoint {
  const OneRmPoint({required this.date, required this.oneRepMaxKg});
  final DateTime date;
  final double oneRepMaxKg;
}

/// Best estimated 1RM per session, oldest first.
List<OneRmPoint> buildOneRmSeries(List<SetInSession> sets) {
  final bestBySession = <int, OneRmPoint>{};
  for (final s in sets) {
    final value = estimateOneRepMax(s.weightKg, s.reps);
    final current = bestBySession[s.sessionId];
    if (current == null || value > current.oneRepMaxKg) {
      bestBySession[s.sessionId] =
          OneRmPoint(date: s.sessionStartedAt, oneRepMaxKg: value);
    }
  }
  return bestBySession.values.toList()
    ..sort((a, b) => a.date.compareTo(b.date));
}

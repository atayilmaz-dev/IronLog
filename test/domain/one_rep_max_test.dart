import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/local/daos/workout_dao.dart';
import 'package:ironlog/domain/one_rep_max.dart';

void main() {
  test('Epley formula', () {
    expect(estimateOneRepMax(100, 10), closeTo(133.33, 0.01));
    expect(estimateOneRepMax(100, 1), 100);
    expect(estimateOneRepMax(0, 10), 0);
    expect(estimateOneRepMax(100, 0), 0);
  });

  test('series keeps the best set per session, sorted by date', () {
    final day1 = DateTime(2026, 11, 1);
    final day2 = DateTime(2026, 11, 8);
    final series = buildOneRmSeries([
      SetInSession(sessionId: 2, sessionStartedAt: day2, reps: 5, weightKg: 110),
      SetInSession(sessionId: 1, sessionStartedAt: day1, reps: 5, weightKg: 100),
      SetInSession(sessionId: 1, sessionStartedAt: day1, reps: 3, weightKg: 105),
    ]);
    expect(series.map((p) => p.date), [day1, day2]);
    expect(series.first.oneRepMaxKg, closeTo(116.67, 0.01)); // 100 x 5
    expect(series.last.oneRepMaxKg, closeTo(128.33, 0.01));
  });
}

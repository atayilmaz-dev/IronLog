import 'package:drift/drift.dart';

/// Exercise catalog, synced from the wger API (or seeded locally).
class Exercises extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// wger exercise id. Unique, so re-syncing updates instead of duplicating.
  /// Locally created fallback exercises use negative ids.
  IntColumn get remoteId => integer().unique()();
  TextColumn get name => text()();
  TextColumn get description => text().withDefault(const Constant(''))();
  TextColumn get categoryName => text().withDefault(const Constant(''))();
  TextColumn get musclesText => text().withDefault(const Constant(''))();

  /// HTTPS thumbnail from wger. Added in schema v2; null when none exists.
  TextColumn get imageUrl => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
}

/// One gym visit. `endedAt == null` means the session is still in progress.
class WorkoutSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  TextColumn get note => text().nullable()();
}

/// One logged set. Deleted automatically with its session.
class WorkoutSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer()
      .references(WorkoutSessions, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId => integer().references(Exercises, #id)();

  /// 1-based position of this set for its exercise within the session.
  IntColumn get setIndex => integer()();
  IntColumn get reps => integer()();
  RealColumn get weightKg => real()();
  DateTimeColumn get createdAt => dateTime()();
}

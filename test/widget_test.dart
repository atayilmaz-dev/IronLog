import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/local/app_database.dart';
import 'package:ironlog/data/remote/wger_api_client.dart';
import 'package:ironlog/data/remote/wger_dtos.dart';
import 'package:ironlog/main.dart';
import 'package:ironlog/presentation/providers/core_providers.dart';
import 'package:material_ui/material_ui.dart';

/// Simulates airplane mode: every catalog request fails.
class OfflineApi extends WgerApiClient {
  @override
  Future<List<CatalogExercise>> fetchCatalog() async =>
      throw const WgerApiException(WgerErrorKind.network, 'offline');
}

/// Lets real database I/O finish, then advances frames. `pumpAndSettle`
/// alone never settles while a loading spinner is animating.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

void main() {
  testWidgets('offline first launch: app works and shows friendly errors',
      (tester) async {
    // In-memory DB; streams close synchronously so the fake test clock
    // never waits on them.
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          wgerApiClientProvider.overrideWithValue(OfflineApi()),
        ],
        child: const IronLogApp(),
      ),
    );
    await settle(tester);

    // Workout tab: empty state with a start button.
    expect(find.text('Ready to lift?'), findsOneWidget);
    expect(find.text('Start workout'), findsOneWidget);

    // Exercises tab: sync failed -> banner with retry, no crash.
    await tester.tap(tab('Exercises'));
    await settle(tester);
    expect(find.textContaining('No internet connection'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    // History and progress: empty states.
    await tester.tap(tab('History'));
    await settle(tester);
    expect(find.text('No workouts yet'), findsOneWidget);

    await tester.tap(tab('Progress'));
    await settle(tester);
    expect(find.text('No progress to show yet'), findsOneWidget);

    // Start a workout from the first tab.
    await tester.tap(tab('Workout'));
    await settle(tester);
    await tester.tap(find.text('Start workout'));
    await settle(tester);
    expect(find.text('Workout started'), findsOneWidget);
    expect(find.text('Add set'), findsOneWidget);

    // Programs work offline too: add Chest Day to the running workout.
    await tester.tap(tab('Programs'));
    await settle(tester);
    expect(find.text('Leg Day'), findsOneWidget);
    await tester.tap(find.text('Chest Day'));
    await settle(tester);
    await tester.tap(find.text('Add to current workout'));
    await settle(tester);

    // Back on the Workout tab with the planned exercises and targets.
    expect(find.text('Chest Day'), findsOneWidget);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('Target 4 × 8 · 0/4 sets'), findsOneWidget);

    // Unmount so stream queries are cancelled. The in-memory DB is simply
    // dropped; awaiting close() inside the fake-async zone would hang.
    await tester.pumpWidget(const SizedBox());
  });
}

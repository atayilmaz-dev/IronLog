# IronLog — project_architecture.md

Course: Mobil Uygulama Programlama (Flutter/Dart) — individual final project
IDE: VS Code
Deadline: presentation Wed 2026-12-02 (10 min: ~6 min slides, ~4 min live demo)
Rule: all identifiers, code comments and commit messages are in English.

---

## 1. Product vision

IronLog is an offline-first workout logger focused on set-by-set tracking and progressive overload.
Differentiation from "AI fitness" apps: no AI coach, no nutrition. Only fast logging, history, charts, PR.
Marketing line: "Log every set in 3 taps. See your strength grow."
Target user: gym-goers who want a simple, fast, private logbook that works without internet.

## 2. Scope

### MVP (must work in the demo)
1. Exercise catalog: fetched from wger API, cached in local DB.
2. Workout session: pick exercise, add sets (reps, weight), finish session.
3. History: list of past sessions with totals.
4. Progress: one line chart (estimated 1RM per exercise over time).
5. Seed button: generates 3-4 weeks of fake history so the demo is never empty.

### Cut (only if MVP is done and frozen)
Routine templates, rest timer, swipe-to-delete, PR badge, theme switch, migrations beyond v1.

## 3. Tech stack (verify versions with `flutter pub add`, do not hardcode from memory)
- Flutter + Dart, Material 3
- State: flutter_riverpod
- Local DB: drift (+ drift_flutter / sqlite3 flutter libs, drift_dev, build_runner)
- HTTP: dio
- Charts: fl_chart
- Lint: flutter_lints

## 4. Architecture (layered, repository pattern)

```
lib/
  main.dart
  core/            error types, Result type, constants, validators
  data/
    local/         drift database, tables, DAOs
    remote/        wger_api_client.dart, DTOs
    repositories/  exercise_repository.dart, workout_repository.dart
  domain/          entities, 1RM calculation, use-cases
  presentation/
    screens/       exercise_list, active_session, history, progress
    widgets/
    providers/
```

Rules:
- Local DB is the single source of truth. UI never calls the API directly.
- API only syncs the exercise catalog into the DB (sync on first launch and on manual refresh).
- Repositories return `Result<T>` (success or typed failure). No raw exceptions reach the UI.

## 5. Data model (Drift)

- `exercises`: id (pk), remoteId (unique), name, description, categoryName, musclesText, updatedAt
- `workout_sessions`: id (pk), startedAt, endedAt (nullable = unfinished session), note (nullable)
- `workout_sets`: id (pk), sessionId (fk, cascade delete), exerciseId (fk), setIndex, reps, weightKg (real), createdAt

Estimated 1RM (Epley): `weightKg * (1 + reps / 30)`. Chart value = max 1RM per exercise per session.

## 6. External API (wger) — verify against live responses before coding DTOs
- Base: https://wger.de/api/v2/
- Likely endpoints: `exerciseinfo/` (exercise + translations), `muscle/`, `exercisecategory/`
- Public read, no API key expected. Paginated (`next` field). Language filter via `language` param.
- Treat every field as nullable. Save one real response to `test/fixtures/` and write DTO parsing tests against it.

## 7. Defensive programming checklist (a PR missing these will not be merged)
- Network: HTTPS only, connect/receive timeout 10 s, one retry with backoff, pagination loop with a hard page cap.
- API data: null/empty name or description handled, HTML stripped from descriptions, duplicates deduped by remoteId, unknown fields ignored.
- Input validation: reps integer 1–100, weight 0–1000 kg (decimal, max 2 decimals), reject NaN/negative, trim notes and cap length.
- UI: disable submit buttons while saving (double-tap protection), empty/error/loading states on every screen.
- DB: writes inside transactions, foreign keys enabled, schemaVersion = 1 with an explicit migration strategy stub.
- Session recovery: on launch, if a session has `endedAt == null`, offer "Resume or discard".
- No secrets in code; no logging of user data; `debugPrint` only in debug mode.
- All async gaps check `mounted` before using BuildContext.

## 8. Test scenarios

### Staging (emulator/simulator, debug build, seed data)
- First launch with internet: catalog downloads, list shows.
- First launch in airplane mode: friendly error + retry button, app does not crash.
- API returns 500 / timeout / malformed JSON: cached data still usable.
- Empty DB, empty history, empty chart: empty states render.
- Kill the app mid-session: resume prompt appears.
- Invalid inputs (0 reps, -5 kg, 99999 kg, empty fields): rejected with message.

### Prod-like (release build on simulator/device)
- `flutter run --release` full demo flow, twice, from a fresh install.
- Demo rehearsal with a stopwatch (target: 4 min).
- Backup: 4-minute screen recording of the full flow.

## 9. Schedule
- Mon evening: `flutter doctor` clean, project created, packages, folder structure, Drift schema + `build_runner`, wger client + fixture, blank app runs.
- Tue: repositories, exercise list, session screen, history, chart, seed button. **Code freeze after about 4 hours of coding**: after that only bug fixes. Then slides + recording.
- Wed: rehearsal only.

## 10. Slide deck map (8 slides)
1. Title (university, department, name, number, course, instructor, project name)
2. Problem and why it is needed
3. Architecture (layers, DB, wger sync) — diagram
4. User flow + screens
5. Widgets and services used (ListView.builder, Form, BottomNavigationBar, fl_chart; Drift, dio, Riverpod)
6. Code highlights: repository sync method, Drift table, 1RM function
7. Challenges and solutions (fill with real issues from Tuesday)
8. Thanks + live demo

## 11. Open items
- Is the 10-page A4 report also due Wednesday? (not shown in the class recording)
- Platform for demo: iOS simulator (Mac) or Android emulator?

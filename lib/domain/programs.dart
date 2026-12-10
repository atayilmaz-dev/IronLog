/// One exercise in a program, with its target.
class ProgramExercise {
  const ProgramExercise(this.name, this.sets, this.reps);

  /// Exact wger exercise name (all of these have photos).
  final String name;
  final int sets;
  final int reps;

  String get target => '$sets × $reps';
}

/// A ready-made workout for one body region.
class WorkoutProgram {
  const WorkoutProgram({
    required this.id,
    required this.title,
    required this.region,
    required this.exercises,
  });

  final String id;
  final String title;
  final String region;
  final List<ProgramExercise> exercises;
}

/// Built-in programs, one per body region.
const List<WorkoutProgram> builtInPrograms = [
  WorkoutProgram(
    id: 'chest',
    title: 'Chest Day',
    region: 'Chest',
    exercises: [
      ProgramExercise('Bench Press', 4, 8),
      ProgramExercise('Incline Bench Press - Dumbbell', 3, 10),
      ProgramExercise('Dips', 3, 10),
      ProgramExercise('Fly With Dumbbells', 3, 12),
    ],
  ),
  WorkoutProgram(
    id: 'back',
    title: 'Back Day',
    region: 'Back',
    exercises: [
      ProgramExercise('Deadlifts', 3, 5),
      ProgramExercise('Pull-ups', 3, 8),
      ProgramExercise('Bent Over Rowing', 4, 8),
      ProgramExercise('Seated Cable Row', 3, 10),
    ],
  ),
  WorkoutProgram(
    id: 'legs',
    title: 'Leg Day',
    region: 'Legs',
    exercises: [
      ProgramExercise('Barbell Full Squat', 4, 8),
      ProgramExercise('Romanian Deadlift', 3, 10),
      ProgramExercise('Leg Press', 3, 12),
      ProgramExercise('Leg Curl', 3, 12),
    ],
  ),
  WorkoutProgram(
    id: 'shoulders',
    title: 'Shoulder Day',
    region: 'Shoulders',
    exercises: [
      ProgramExercise('Shoulder Press, Dumbbells', 4, 8),
      ProgramExercise('Lateral Raises', 3, 12),
      ProgramExercise('Rear Delt Raises', 3, 12),
      ProgramExercise('Shrugs, Dumbbells', 3, 12),
    ],
  ),
  WorkoutProgram(
    id: 'arms',
    title: 'Arm Day',
    region: 'Arms',
    exercises: [
      ProgramExercise('Biceps Curls With Barbell', 3, 10),
      ProgramExercise('Hammer Curls', 3, 12),
      ProgramExercise('Skullcrusher SZ-bar', 3, 10),
      ProgramExercise('Triceps Pushdown', 3, 12),
    ],
  ),
  WorkoutProgram(
    id: 'core',
    title: 'Core Day',
    region: 'Abs',
    exercises: [
      ProgramExercise('Crunches', 3, 15),
      ProgramExercise('Leg Raises, Lying', 3, 12),
      ProgramExercise('Russian Twist', 3, 20),
      ProgramExercise('Barbell Ab Rollout', 3, 10),
    ],
  ),
];

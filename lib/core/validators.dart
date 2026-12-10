import 'constants.dart';

final RegExp _repsPattern = RegExp(r'^\d{1,3}$');
// Accepts both "62.5" and "62,5" (Turkish keyboards use a comma).
final RegExp _weightPattern = RegExp(r'^\d{1,4}([.,]\d{1,2})?$');

/// Input validation for set entry. Each `validate*` returns an error
/// message, or null when the input is valid (matches `FormField.validator`).
abstract final class Validators {
  static String? validateReps(String? raw) {
    final input = raw?.trim() ?? '';
    if (input.isEmpty) return 'Enter reps';
    if (!_repsPattern.hasMatch(input)) return 'Reps must be a whole number';
    final reps = int.parse(input);
    if (reps < AppConstants.minReps || reps > AppConstants.maxReps) {
      return 'Reps must be ${AppConstants.minReps}–${AppConstants.maxReps}';
    }
    return null;
  }

  static String? validateWeight(String? raw) {
    final input = raw?.trim() ?? '';
    if (input.isEmpty) return 'Enter weight';
    if (!_weightPattern.hasMatch(input)) {
      return 'Use a number with up to 2 decimals';
    }
    final weight = double.parse(input.replaceAll(',', '.'));
    if (weight.isNaN ||
        weight < AppConstants.minWeightKg ||
        weight > AppConstants.maxWeightKg) {
      return 'Weight must be 0–${AppConstants.maxWeightKg.toInt()} kg';
    }
    return null;
  }

  /// Parses reps that already passed [validateReps].
  static int parseReps(String raw) => int.parse(raw.trim());

  /// Parses weight that already passed [validateWeight].
  static double parseWeight(String raw) =>
      double.parse(raw.trim().replaceAll(',', '.'));

  /// Trims a note and caps its length. Returns null when empty.
  static String? normalizeNote(String? raw) {
    final note = raw?.trim() ?? '';
    if (note.isEmpty) return null;
    return note.length > AppConstants.maxNoteLength
        ? note.substring(0, AppConstants.maxNoteLength)
        : note;
  }
}

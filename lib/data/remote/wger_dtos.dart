import '../../core/text_utils.dart';

// Every field from the API is treated as nullable / possibly the wrong type.
// Parsers return null for unusable items instead of throwing, so one bad
// record never breaks the whole sync.

int? _asInt(Object? v) => v is int ? v : (v is String ? int.tryParse(v) : null);

String _asTrimmedString(Object? v) => v is String ? v.trim() : '';

List<int> _asIntList(Object? v) =>
    v is List ? v.map(_asInt).whereType<int>().toList() : const [];

/// One page of a paginated wger endpoint.
class PagedResponse {
  const PagedResponse({required this.results, this.next});

  final List<Map<String, dynamic>> results;
  final String? next;

  /// Throws [FormatException] when the body is not a paginated object.
  factory PagedResponse.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Expected a JSON object');
    }
    final results = json['results'];
    if (results is! List) {
      throw const FormatException('Missing "results" list');
    }
    final next = json['next'];
    return PagedResponse(
      results: results.whereType<Map<String, dynamic>>().toList(),
      next: next is String && next.isNotEmpty ? next : null,
    );
  }
}

class CategoryDto {
  const CategoryDto({required this.id, required this.name});
  final int id;
  final String name;

  static CategoryDto? tryParse(Map<String, dynamic> json) {
    final id = _asInt(json['id']);
    final name = _asTrimmedString(json['name']);
    if (id == null || name.isEmpty) return null;
    return CategoryDto(id: id, name: name);
  }
}

class MuscleDto {
  const MuscleDto({required this.id, required this.name});
  final int id;

  /// Common English name ("Biceps") when available, else the Latin one.
  final String name;

  static MuscleDto? tryParse(Map<String, dynamic> json) {
    final id = _asInt(json['id']);
    final common = _asTrimmedString(json['name_en']);
    final latin = _asTrimmedString(json['name']);
    final name = common.isNotEmpty ? common : latin;
    if (id == null || name.isEmpty) return null;
    return MuscleDto(id: id, name: name);
  }
}

/// Language-independent exercise data from `exercise/`.
class ExerciseBaseDto {
  const ExerciseBaseDto({
    required this.id,
    required this.categoryId,
    required this.muscleIds,
  });
  final int id;
  final int? categoryId;
  final List<int> muscleIds;

  static ExerciseBaseDto? tryParse(Map<String, dynamic> json) {
    final id = _asInt(json['id']);
    if (id == null) return null;
    return ExerciseBaseDto(
      id: id,
      categoryId: _asInt(json['category']),
      muscleIds: _asIntList(json['muscles']),
    );
  }
}

/// Name and description in one language from `exercise-translation/`.
class TranslationDto {
  const TranslationDto({
    required this.exerciseId,
    required this.name,
    required this.description,
  });
  final int exerciseId;
  final String name;

  /// Plain text, HTML already stripped.
  final String description;

  static TranslationDto? tryParse(Map<String, dynamic> json) {
    final exerciseId = _asInt(json['exercise']);
    final name = _asTrimmedString(json['name']);
    if (exerciseId == null || name.isEmpty) return null;
    return TranslationDto(
      exerciseId: exerciseId,
      name: name,
      description: stripHtml(json['description'] as String?),
    );
  }
}

/// Main photo of an exercise from `exerciseimage/`.
class ExerciseImageDto {
  const ExerciseImageDto({required this.exerciseId, required this.url});
  final int exerciseId;
  final String url;

  static const _supportedExtensions = {'png', 'jpg', 'jpeg', 'gif', 'webp'};

  /// Prefers the 400px thumbnail (always PNG/JPG). Falls back to the
  /// original only when Flutter can decode its format. HTTPS wger URLs only.
  static ExerciseImageDto? tryParse(Map<String, dynamic> json) {
    final exerciseId = _asInt(json['exercise']);
    if (exerciseId == null || json['is_main'] == false) return null;

    final thumbnails = json['thumbnails'];
    final medium = thumbnails is Map ? _asTrimmedString(thumbnails['medium']) : '';
    final original = _asTrimmedString(json['image']);
    final extension = original.split('.').last.toLowerCase();

    final url = medium.isNotEmpty
        ? medium
        : (_supportedExtensions.contains(extension) ? original : '');
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host != 'wger.de') {
      return null;
    }
    return ExerciseImageDto(exerciseId: exerciseId, url: url);
  }
}

/// A catalog entry ready to be stored locally.
class CatalogExercise {
  const CatalogExercise({
    required this.remoteId,
    required this.name,
    required this.description,
    required this.categoryName,
    required this.musclesText,
    this.imageUrl,
  });
  final int remoteId;
  final String name;
  final String description;
  final String categoryName;
  final String musclesText;
  final String? imageUrl;
}

/// Joins the four endpoints into catalog entries.
///
/// Exercises without an English name are skipped. Duplicates (same exercise
/// id) are collapsed, keeping the first translation seen.
List<CatalogExercise> buildCatalog({
  required List<ExerciseBaseDto> bases,
  required List<TranslationDto> translations,
  required List<CategoryDto> categories,
  required List<MuscleDto> muscles,
  List<ExerciseImageDto> images = const [],
}) {
  final imageById = <int, String>{};
  for (final i in images) {
    imageById.putIfAbsent(i.exerciseId, () => i.url);
  }
  final categoryById = {for (final c in categories) c.id: c.name};
  final muscleById = {for (final m in muscles) m.id: m.name};
  final translationById = <int, TranslationDto>{};
  for (final t in translations) {
    translationById.putIfAbsent(t.exerciseId, () => t);
  }

  final byRemoteId = <int, CatalogExercise>{};
  for (final base in bases) {
    final t = translationById[base.id];
    if (t == null || byRemoteId.containsKey(base.id)) continue;
    final muscleNames = base.muscleIds
        .map((id) => muscleById[id])
        .whereType<String>()
        .toSet()
        .join(', ');
    byRemoteId[base.id] = CatalogExercise(
      remoteId: base.id,
      name: t.name,
      description: t.description,
      categoryName: categoryById[base.categoryId] ?? '',
      musclesText: muscleNames,
      imageUrl: imageById[base.id],
    );
  }
  return byRemoteId.values.toList();
}

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/remote/wger_dtos.dart';

/// Real responses saved from https://wger.de/api/v2/ on 2026-11-30.
Object? fixture(String name) =>
    jsonDecode(File('test/fixtures/$name').readAsStringSync());

void main() {
  test('parses real category response', () {
    final page = PagedResponse.fromJson(fixture('categories.json'));
    final categories = page.results.map(CategoryDto.tryParse).nonNulls.toList();
    expect(categories, hasLength(8));
    expect(categories.map((c) => c.name), contains('Chest'));
    expect(page.next, isNull);
  });

  test('parses real muscle response, preferring the common English name', () {
    final page = PagedResponse.fromJson(fixture('muscles.json'));
    final muscles = page.results.map(MuscleDto.tryParse).nonNulls.toList();
    expect(muscles, isNotEmpty);
    expect(muscles.map((m) => m.name), contains('Biceps'));
  });

  test('parses real exercise and translation pages', () {
    final bases = PagedResponse.fromJson(fixture('exercises_page.json'));
    final translations =
        PagedResponse.fromJson(fixture('translations_page.json'));

    final parsedBases = bases.results.map(ExerciseBaseDto.tryParse).nonNulls;
    final parsedTranslations =
        translations.results.map(TranslationDto.tryParse).nonNulls;

    expect(parsedBases, hasLength(bases.results.length));
    expect(parsedTranslations, isNotEmpty);
    expect(bases.next, startsWith('https://wger.de/'));
    for (final t in parsedTranslations) {
      expect(t.name, isNotEmpty);
      expect(t.description, isNot(contains('<')));
    }
  });

  test('parses real image response, preferring safe thumbnails', () {
    final page = PagedResponse.fromJson(fixture('images_page.json'));
    final images = page.results.map(ExerciseImageDto.tryParse).nonNulls;
    expect(images, isNotEmpty);
    for (final i in images) {
      expect(i.url, startsWith('https://wger.de/'));
      expect(i.url, matches(RegExp(r'\.(png|jpe?g|gif|webp)$')));
    }
  });

  test('image parser rejects unsafe or undecodable urls', () {
    expect(
      ExerciseImageDto.tryParse({
        'exercise': 1,
        'image': 'http://wger.de/a.png', // not https
      }),
      isNull,
    );
    expect(
      ExerciseImageDto.tryParse({
        'exercise': 1,
        'image': 'https://wger.de/a.avif', // no thumbnail, unsupported
      }),
      isNull,
    );
    expect(
      ExerciseImageDto.tryParse({
        'exercise': 1,
        'image': 'https://evil.example.com/a.png',
      }),
      isNull,
    );
  });

  test('bad records are skipped, not thrown', () {
    expect(CategoryDto.tryParse({'id': 'x', 'name': null}), isNull);
    expect(TranslationDto.tryParse({'exercise': 1, 'name': '   '}), isNull);
    expect(ExerciseBaseDto.tryParse({'id': 3, 'muscles': 'oops'})!.muscleIds,
        isEmpty);
  });

  test('non-paginated bodies throw FormatException', () {
    expect(() => PagedResponse.fromJson('html page'), throwsFormatException);
    expect(() => PagedResponse.fromJson({'detail': 'x'}), throwsFormatException);
  });

  test('buildCatalog joins, skips untranslated and dedupes', () {
    final catalog = buildCatalog(
      bases: const [
        ExerciseBaseDto(id: 1, categoryId: 11, muscleIds: [4, 4, 99]),
        ExerciseBaseDto(id: 1, categoryId: 11, muscleIds: [4]),
        ExerciseBaseDto(id: 2, categoryId: null, muscleIds: []),
      ],
      translations: const [
        TranslationDto(exerciseId: 1, name: 'Bench Press', description: ''),
      ],
      categories: const [CategoryDto(id: 11, name: 'Chest')],
      muscles: const [MuscleDto(id: 4, name: 'Chest')],
      images: const [
        ExerciseImageDto(exerciseId: 1, url: 'https://wger.de/bench.png'),
      ],
    );
    expect(catalog, hasLength(1));
    expect(catalog.single.imageUrl, 'https://wger.de/bench.png');
    expect(catalog.single.name, 'Bench Press');
    expect(catalog.single.categoryName, 'Chest');
    expect(catalog.single.musclesText, 'Chest');
  });
}

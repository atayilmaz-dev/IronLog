import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ironlog/data/remote/wger_api_client.dart';

/// Serves canned responses instead of hitting the network.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);
  final ResponseBody Function(RequestOptions options, int call) handler;
  final List<Uri> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options.uri);
    return handler(options, requests.length);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody jsonBody(Object body, [int status = 200]) => ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

WgerApiClient clientWith(FakeAdapter adapter) {
  final dio = WgerApiClient.createDio()..httpClientAdapter = adapter;
  return WgerApiClient(dio: dio, retryDelay: Duration.zero);
}

void main() {
  test('follows pagination via next links', () async {
    final adapter = FakeAdapter((o, call) => call == 1
        ? jsonBody({
            'next': 'https://wger.de/api/v2/exercisecategory/?offset=1',
            'results': [
              {'id': 1, 'name': 'Abs'},
            ],
          })
        : jsonBody({
            'next': null,
            'results': [
              {'id': 2, 'name': 'Legs'},
            ],
          }));

    final categories = await clientWith(adapter).fetchCategories();
    expect(categories.map((c) => c.name), ['Abs', 'Legs']);
    expect(adapter.requests, hasLength(2));
    expect(adapter.requests.first.scheme, 'https');
  });

  test('ignores next links to other hosts or plain http', () async {
    final adapter = FakeAdapter((o, call) => jsonBody({
          'next': 'http://evil.example.com/page2',
          'results': [
            {'id': 1, 'name': 'Abs'},
          ],
        }));
    final categories = await clientWith(adapter).fetchCategories();
    expect(categories, hasLength(1));
    expect(adapter.requests, hasLength(1));
  });

  test('retries once after a 500, then succeeds', () async {
    final adapter = FakeAdapter((o, call) => call == 1
        ? jsonBody({'detail': 'boom'}, 500)
        : jsonBody({'next': null, 'results': []}));
    await clientWith(adapter).fetchCategories();
    expect(adapter.requests, hasLength(2));
  });

  test('gives up after one retry with a server error', () async {
    final adapter = FakeAdapter((o, call) => jsonBody({'detail': 'x'}, 503));
    await expectLater(
      clientWith(adapter).fetchCategories(),
      throwsA(isA<WgerApiException>()
          .having((e) => e.kind, 'kind', WgerErrorKind.server)),
    );
    expect(adapter.requests, hasLength(2));
  });

  test('404 is not retried', () async {
    final adapter = FakeAdapter((o, call) => jsonBody({'detail': 'x'}, 404));
    await expectLater(
      clientWith(adapter).fetchCategories(),
      throwsA(isA<WgerApiException>()
          .having((e) => e.kind, 'kind', WgerErrorKind.badResponse)),
    );
    expect(adapter.requests, hasLength(1));
  });

  test('malformed JSON becomes a badResponse error', () async {
    final adapter = FakeAdapter((o, call) => ResponseBody.fromString(
          '{"results": [ broken',
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ));
    await expectLater(
      clientWith(adapter).fetchCategories(),
      throwsA(isA<WgerApiException>()
          .having((e) => e.kind, 'kind', WgerErrorKind.badResponse)),
    );
  });

  test('catalog still loads when the image endpoint fails', () async {
    final adapter = FakeAdapter((o, call) {
      final path = o.uri.path;
      if (path.contains('exerciseimage')) return jsonBody({'detail': 'x'}, 500);
      final results = switch (path) {
        _ when path.contains('exercisecategory') => [
            {'id': 11, 'name': 'Chest'},
          ],
        _ when path.contains('muscle') => [
            {'id': 4, 'name': 'Pectoralis', 'name_en': 'Chest'},
          ],
        _ when path.contains('exercise-translation') => [
            {'exercise': 1, 'name': 'Bench Press', 'description': '<p>x</p>'},
          ],
        _ => [
            {'id': 1, 'category': 11, 'muscles': [4]},
          ],
      };
      return jsonBody({'next': null, 'results': results});
    });
    final catalog = await clientWith(adapter).fetchCatalog();
    expect(catalog.single.name, 'Bench Press');
    expect(catalog.single.imageUrl, isNull);
  });

  test('stops at the page cap even if next never ends', () async {
    final adapter = FakeAdapter((o, call) => jsonBody({
          'next': 'https://wger.de/api/v2/muscle/?offset=$call',
          'results': [
            {'id': call, 'name': 'M$call'},
          ],
        }));
    final muscles = await clientWith(adapter).fetchMuscles();
    expect(muscles, hasLength(10));
  });
}

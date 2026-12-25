import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:replicate/replicate.dart';
import 'package:test/test.dart';

Map<String, dynamic> prediction({
  String status = 'starting',
  Object? output,
  Object? logs,
  Object? metrics,
  Object? error,
  bool dataRemoved = false,
  String? streamUrl,
}) =>
    {
      'id': 'pred-1',
      'version': 'hidden',
      'model': 'owner/model',
      'created_at': '2026-12-25T00:00:00Z',
      'input': dataRemoved ? null : {'text': 'test'},
      'status': status,
      'output': output,
      'logs': logs,
      'metrics': metrics,
      'data_removed': dataRemoved,
      'error': error,
      'urls': {
        'get': 'https://api.replicate.com/v1/predictions/pred-1',
        'cancel': 'https://api.replicate.com/v1/predictions/pred-1/cancel',
        'web': 'https://replicate.com/p/pred-1',
        if (streamUrl != null) 'stream': streamUrl,
      },
    };

http.Response jsonResponse(Object? body,
        [int status = 200, Map<String, String> headers = const {}]) =>
    http.Response(jsonEncode(body), status,
        headers: {'content-type': 'application/json', ...headers});

ReplicateClient mocked(FutureOr<http.Response> Function(http.Request) handle) =>
    ReplicateClient(
        apiToken: 'unit-test-token',
        httpClient: MockClient((request) async => handle(request)));

void main() {
  test('legacy facade validates key and new facade preserves independence',
      () async {
    expect(() => Replicate.instance, throwsA(isA<MissingApiKeyException>()));
    Replicate.apiKey = 'legacy-only';
    expect(Replicate.instance.predictions, isA<ReplicatePrediction>());
    final first = ReplicateClient(
        apiToken: 'first',
        httpClient: MockClient((r) async {
          expect(r.headers['authorization'], 'Bearer first');
          return jsonResponse({'username': 'first'});
        }));
    final second = ReplicateClient(
        apiToken: 'second',
        httpClient: MockClient((r) async {
          expect(r.headers['authorization'], 'Bearer second');
          return jsonResponse({'username': 'second'});
        }));
    expect((await first.account())['username'], 'first');
    expect((await second.account())['username'], 'second');
    first.close();
    second.close();
  });

  test(
      'prediction decoding handles nullable logs/input/metrics and integer timing (#2 #4 #8)',
      () async {
    final p = Prediction.fromJson(prediction(dataRemoved: true));
    expect(p.input, isEmpty);
    expect(p.metrics, isEmpty);
    expect(p.logs, isNull);
    expect(p.dataRemoved, isTrue);
    final success = FetchedPrediction.fromJson(prediction(
      status: 'succeeded',
      output: ['https://replicate.delivery/a'],
      metrics: {'predict_time': 2, 'total_time': 4.5},
    ));
    expect(success.timing.predictTime, 2.0);
    expect(success.timing.totalTime, 4.5);
    expect(success.output, isA<List>());
    expect(success.isTerminated, isTrue);
    expect(Prediction.fromJson(prediction(status: 'aborted')).isTerminated,
        isTrue);
    expect(Prediction.fromJson(prediction(status: 'future-state')).status,
        PredictionStatus.unknown);
  });

  test('successful HTTP can represent model failure and retain error',
      () async {
    final client = mocked((r) =>
        jsonResponse(prediction(status: 'failed', error: 'model failed')));
    final p = await client.predictions.get(id: 'pred-1');
    expect(p.error, 'model failed');
    expect(p.status, PredictionStatus.failed);
    expect(p.isTerminated, isTrue);
  });

  test(
      'unified prediction create uses Bearer, webhooks and sync/deadline headers',
      () async {
    final c = mocked((r) {
      expect(r.method, 'POST');
      expect(r.url.toString(), 'https://api.replicate.com/v1/predictions');
      expect(r.headers['authorization'], 'Bearer unit-test-token');
      expect(r.headers['prefer'], 'wait=12');
      expect(r.headers['cancel-after'], '5m');
      expect(jsonDecode(r.body), {
        'version': 'owner/model',
        'input': {'prompt': 'hi'},
        'webhook': 'https://example.test/webhook',
        'webhook_events_filter': ['completed'],
      });
      expect(r.followRedirects, isFalse);
      return jsonResponse(
          prediction(status: 'succeeded', output: 'answer'), 201);
    });
    final p = await c.predictions.create(
      version: 'owner/model',
      input: {'prompt': 'hi'},
      webhook: 'https://example.test/webhook',
      webhookEventsFilter: ['completed'],
      waitSeconds: 12,
      cancelAfter: '5m',
    );
    expect(p.output, 'answer');
    expect(p.status, PredictionStatus.succeeded);
  });

  test('official and deployment prediction routes accept 202', () async {
    final urls = <String>[];
    final c = mocked((r) {
      urls.add(r.url.path);
      expect(jsonDecode(r.body), {'input': {}});
      return jsonResponse(prediction(), 202);
    });
    await c.predictions
        .createForModel(modelOwner: 'me', modelName: 'official', input: {});
    await c.predictions.createForDeployment(
        deploymentOwner: 'me', deploymentName: 'service', input: {});
    expect(urls, [
      '/v1/models/me/official/predictions',
      '/v1/deployments/me/service/predictions'
    ]);
  });

  test('errors check HTTP status and non-JSON body; no automatic paid retry',
      () async {
    var requests = 0;
    final c = mocked((r) {
      requests++;
      return jsonResponse({'detail': 'rate limit'}, 429, {'retry-after': '5'});
    });
    await expectLater(
        c.predictions.create(version: 'x', input: {}),
        throwsA(
          isA<ReplicateException>()
              .having((e) => e.statsCode, 'legacy', 429)
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.message, 'message', 'rate limit')
              .having((e) => e.retryAfter, 'retryAfter', '5'),
        ));
    expect(requests, 1);
    final bad = mocked((r) => http.Response('<html>Bad Gateway</html>', 502));
    await expectLater(
        bad.account(),
        throwsA(isA<ReplicateException>()
            .having((e) => e.statusCode, 'statusCode', 502)));
  });

  test('polling emits first state and only changes, completes on terminal (#5)',
      () async {
    var i = 0;
    final c = mocked((r) => jsonResponse(prediction(
          status: ['starting', 'processing', 'processing', 'succeeded'][i++],
        )));
    final result = await c.predictions
        .snapshots(
            id: 'pred-1', pollingInterval: const Duration(milliseconds: 1))
        .toList();
    expect(result.map((p) => p.status), [
      PredictionStatus.starting,
      PredictionStatus.processing,
      PredictionStatus.succeeded
    ]);
    expect(i, 4);
  });

  test(
      'wait returns terminal state; canceling polling stops subsequent requests',
      () async {
    var i = 0;
    final c = mocked((r) =>
        jsonResponse(prediction(status: ++i == 2 ? 'aborted' : 'processing')));
    expect(
        (await c.predictions.waitFor('pred-1',
                pollingInterval: const Duration(milliseconds: 1)))
            .status,
        PredictionStatus.aborted);
    i = 0;
    await c.predictions
        .snapshots(
            id: 'pred-1', pollingInterval: const Duration(milliseconds: 20))
        .first;
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(i, 1);
  });

  test('polling timeout stops requests without canceling prediction', () async {
    final methods = <String>[];
    final c = mocked((r) {
      methods.add(r.method);
      return jsonResponse(prediction(status: 'processing'));
    });
    await expectLater(
        c.predictions.waitFor('pred-1',
            pollingInterval: const Duration(milliseconds: 1),
            timeout: const Duration(milliseconds: 30)),
        throwsA(isA<TimeoutException>()));
    final count = methods.length;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(methods.length, count);
    expect(methods.every((m) => m == 'GET'), isTrue);
  });

  test('pagination preserves query and rejects URL outside configured base',
      () async {
    var i = 0;
    final c = mocked((r) {
      expect(r.url.host, 'api.replicate.com');
      i++;
      if (i == 1) {
        expect(
            r.url.queryParameters['created_after'], '2025-01-01T00:00:00.000Z');
        return jsonResponse({
          'results': [prediction()],
          'next': 'https://api.replicate.com/v1/predictions?cursor=next',
          'previous': null
        });
      }
      expect(r.url.queryParameters['cursor'], 'next');
      return jsonResponse({
        'results': [],
        'next': 'https://evil.example/v1/predictions',
        'previous': null
      });
    });
    final page = await c.predictions.list(createdAfter: DateTime.utc(2025));
    expect(page.results, hasLength(1));
    expect(page.hasNextPage, isTrue);
    await expectLater(page.previous(), throwsA(isA<NoPreviousPageException>()));
    final next = await page.next();
    await expectLater(next.next(), throwsArgumentError);
    expect(i, 2);
  });

  test(
      'SSE decodes CRLF, fragments, multiline output and done; signed host gets no API token',
      () async {
    final c = mocked((r) {
      expect(r.url.host, 'stream.replicate.com');
      expect(r.headers['authorization'], isNull);
      expect(r.headers['accept'], 'text/event-stream');
      return http.Response(
          ':heartbeat\r\nevent: output\r\nid: abc\r\ndata: first\r\ndata: second\r\n\r\nevent: done\r\ndata: {}\r\n\r\n',
          200,
          headers: {'content-type': 'text/event-stream'});
    });
    final events = await c.predictions
        .stream(Prediction.fromJson(prediction(
          streamUrl: 'https://stream.replicate.com/v1/files/signed-token',
        )))
        .toList();
    expect(events.map((e) => e.event), ['output', 'done']);
    expect(events.first.id, 'abc');
    expect(events.first.data, 'first\nsecond');
    expect(events.last.jsonData, {});
  });

  test('legacy documented SSE host receives scoped bearer; fake host rejected',
      () async {
    final c = mocked((r) {
      expect(r.url.host, 'streaming.api.replicate.com');
      expect(r.headers['authorization'], 'Bearer unit-test-token');
      return http.Response('event: done\ndata: {}\n\n', 200,
          headers: {'content-type': 'text/event-stream'});
    });
    final p = Prediction.fromJson(prediction(
        streamUrl: 'https://streaming.api.replicate.com/v1/predictions/id'));
    expect(await c.predictions.stream(p).toList(), hasLength(1));
    final bad = Prediction.fromJson(
        prediction(streamUrl: 'https://evil.example/v1/predictions/id'));
    await expectLater(c.predictions.stream(bad).toList(), throwsArgumentError);
  });

  test('SSE detects premature termination and documented 408 comment',
      () async {
    for (final body in [
      'event: output\ndata: x\n\n',
      ':408: 408 Request Timeout\n\n'
    ]) {
      final c = mocked((r) => http.Response(body, 200,
          headers: {'content-type': 'text/event-stream'}));
      await expectLater(
          c.predictions
              .stream(Prediction.fromJson(prediction(
                streamUrl: 'https://stream.replicate.com/v1/files/signed',
              )))
              .toList(),
          throwsFormatException);
    }
  });

  test('tokenless proxy never gets provider token (#7)', () async {
    final client = ReplicateClient.proxy(
      baseUri: Uri.parse('https://app.example/replicate/v1/'),
      httpClient: MockClient((r) async {
        expect(r.url.toString(), 'https://app.example/replicate/v1/account');
        expect(r.headers['authorization'], isNull);
        return jsonResponse({'username': 'proxy'});
      }),
    );
    expect((await client.account())['username'], 'proxy');
  });

  test('model list/readme/delete and version routes', () async {
    final c = mocked((r) {
      final p = r.url.path;
      if (r.method == 'DELETE') return http.Response('', 202);
      if (p.endsWith('/readme')) return http.Response('# README', 200);
      if (p.endsWith('/versions')) {
        return jsonResponse({
          'next': null,
          'previous': null,
          'results': [
            {'id': 'v1'}
          ]
        });
      }
      return jsonResponse({
        'url': 'https://replicate.com/me/model',
        'owner': 'me',
        'name': 'model',
        'description': null,
        'run_count': 1,
        'is_official': true
      });
    });
    final model = await c.models.get(modelOwner: 'me', modelName: 'model');
    expect(model.isOfficial, isTrue);
    expect(model.description, isEmpty);
    final versions =
        await c.models.versions(modelOwner: 'me', modelName: 'model');
    expect(versions.results.single.id, 'v1');
    expect(await c.models.readme(modelOwner: 'me', modelName: 'model'),
        '# README');
    await c.models
        .delete(modelOwner: 'me', modelName: 'model', versionId: 'v1');
  });

  test(
      'account/search/hardware/deployments/trainings/files match reference operations',
      () async {
    final paths = <String>[];
    final c = mocked((r) {
      paths.add('${r.method} ${r.url.path}');
      if (r.method == 'DELETE') return http.Response('', 204);
      if (r.url.path == '/v1/hardware') {
        return jsonResponse([
          {'sku': 'cpu', 'name': 'CPU'}
        ]);
      }
      if (r.url.path == '/v1/search') {
        expect(r.url.queryParameters, {'query': 'hello world', 'limit': '10'});
      }
      if (r.url.path == '/v1/deployments' && r.method == 'POST') {
        expect(jsonDecode(r.body)['max_instances'], 3);
      }
      if (r.url.path.endsWith('/trainings') && r.method == 'POST') {
        expect(jsonDecode(r.body)['destination'], 'me/dest');
      }
      if (r.url.path == '/v1/webhooks/default/secret') {
        return jsonResponse({'key': 'mock-secret'});
      }
      return jsonResponse(
          {'id': 'test', 'results': [], 'next': null, 'previous': null});
    });
    await c.account();
    await c.search('hello world', limit: 10);
    await c.hardware();
    await c.deployments.create(
        name: 'dep',
        model: 'me/m',
        version: 'v',
        hardware: 'cpu',
        minInstances: 0,
        maxInstances: 3);
    await c.deployments.list();
    await c.deployments.update(owner: 'me', name: 'dep', maxInstances: 2);
    await c.deployments.delete(owner: 'me', name: 'dep');
    await c.trainings.create(
        modelOwner: 'me',
        modelName: 'm',
        versionId: 'v',
        destination: 'me/dest',
        input: {});
    await c.trainings.list();
    await c.trainings.cancel('test');
    await c.files.list();
    await c.files.get('test');
    await c.files.delete('test');
    expect(await c.defaultWebhookSecret(), 'mock-secret');
    expect(
        paths,
        containsAll([
          'GET /v1/account',
          'GET /v1/search',
          'GET /v1/hardware',
          'POST /v1/deployments',
          'PATCH /v1/deployments/me/dep',
          'DELETE /v1/deployments/me/dep',
          'POST /v1/models/me/m/versions/v/trainings',
          'GET /v1/trainings',
          'POST /v1/trainings/test/cancel',
          'GET /v1/files/test',
          'DELETE /v1/files/test',
          'GET /v1/webhooks/default/secret'
        ]));
  });

  test(
      'file multipart upload and signed download do not expose token to another origin',
      () async {
    final c = mocked((r) {
      if (r.method == 'POST') {
        expect(r.headers['content-type'], startsWith('multipart/form-data;'));
        expect(r.body, contains('filename="test.txt"'));
        expect(r.body, contains('contents'));
        expect(r.body, contains('metadata'));
        return jsonResponse({'id': 'file-1'}, 201);
      }
      expect(r.headers['authorization'], isNull);
      return http.Response('contents', 200);
    });
    expect(
        (await c.files.create(
            bytes: utf8.encode('contents'),
            filename: 'test.txt',
            contentType: 'text/plain',
            metadata: {'fixture': true}))['id'],
        'file-1');
    expect(
        utf8.decode(await c.files.download(
            'https://api.replicate.com/v1/files/file-1/download?owner=abc&expiry=100&signature=x')),
        'contents');
    await expectLater(
        c.files.download('https://evil.example/file'), throwsArgumentError);
  });

  test('proxy disallows non-local plaintext and cross-origin stream forwarding',
      () async {
    expect(
        () => ReplicateClient.proxy(
            baseUri: Uri.parse('http://unsafe.example/v1/')),
        throwsArgumentError);
    final c = ReplicateClient.proxy(
      baseUri: Uri.parse('https://app.example/replicate/v1/'),
      httpClient: MockClient((request) async {
        fail('No cross-origin request may be sent from proxy mode.');
      }),
    );
    final p = Prediction.fromJson(
        prediction(streamUrl: 'https://stream.replicate.com/v1/files/signed'));
    await expectLater(c.predictions.stream(p).toList(), throwsArgumentError);
    expect(
        () => ReplicateClient.proxy(baseUri: Uri.parse('http://localhost/v1/')),
        returnsNormally);
  });

  test(
      'remaining official routes: typed models, examples, collections and cancellation',
      () async {
    final operations = <String>[];
    final c = mocked((r) {
      final path = r.url.path;
      operations.add('${r.method} $path');
      if (r.method == 'DELETE') return http.Response('', 204);
      if (path == '/v1/predictions/pred-1/cancel') {
        return jsonResponse(prediction(status: 'canceled'));
      }
      if (path == '/v1/collections') {
        return jsonResponse({
          'results': [
            {'name': 'images', 'slug': 'images', 'description': 'images'}
          ],
          'next': null,
          'previous': null,
        });
      }
      if (path == '/v1/collections/images') {
        return jsonResponse({
          'name': 'images',
          'slug': 'images',
          'description': 'images',
          'models': [],
        });
      }
      if (path.endsWith('/examples')) {
        return jsonResponse({
          'results': [prediction()],
          'next': null,
          'previous': null,
        });
      }
      if (path.endsWith('/versions/v1')) {
        return jsonResponse({'id': 'v1', 'created_at': '2025-01-01T00:00:00Z'});
      }
      final model = {
        'url': 'https://replicate.com/me/m',
        'owner': 'me',
        'name': 'm'
      };
      if (path == '/v1/models' && r.method == 'GET') {
        return jsonResponse({
          'results': [model],
          'next': null,
          'previous': null,
        });
      }
      if (path == '/v1/models' && r.method == 'POST') {
        expect(jsonDecode(r.body)['hardware'], 'cpu');
        return jsonResponse(model, 201);
      }
      if (path == '/v1/models/me/m' && r.method == 'PATCH') {
        expect(jsonDecode(r.body)['description'], 'updated');
        return jsonResponse({...model, 'description': 'updated'});
      }
      if (path == '/v1/deployments/me/dep' || path == '/v1/trainings/tr-1') {
        return jsonResponse({'id': 'resource'});
      }
      fail('Unexpected route: ${r.method} $path');
    });
    expect(
        (await c.models.list(sortBy: 'model_created_at', sortDirection: 'desc'))
            .results
            .single
            .name,
        'm');
    await c.models
        .create(owner: 'me', name: 'm', visibility: 'private', hardware: 'cpu');
    final m = await c.models.update(
        modelOwner: 'me', modelName: 'm', changes: {'description': 'updated'});
    expect(m.description, 'updated');
    await c.models.deleteModel(modelOwner: 'me', modelName: 'm');
    expect(
        (await c.models.examples(modelOwner: 'me', modelName: 'm'))
            .results
            .single
            .id,
        'pred-1');
    expect(
        (await c.models
                .version(modelOwner: 'me', modelName: 'm', versionId: 'v1'))
            .id,
        'v1');
    expect((await c.collections.list()).results.single.slug, 'images');
    expect((await c.collections.get('images')).models, isEmpty);
    expect((await c.predictions.cancelPrediction(id: 'pred-1')).status,
        PredictionStatus.canceled);
    expect(
        (await c.deployments.get(owner: 'me', name: 'dep'))['id'], 'resource');
    expect((await c.trainings.get('tr-1'))['id'], 'resource');
    expect(
        operations,
        containsAll([
          'GET /v1/models',
          'POST /v1/models',
          'PATCH /v1/models/me/m',
          'DELETE /v1/models/me/m',
          'GET /v1/models/me/m/examples',
          'GET /v1/models/me/m/versions/v1',
          'GET /v1/collections',
          'GET /v1/collections/images',
          'POST /v1/predictions/pred-1/cancel',
          'GET /v1/deployments/me/dep',
          'GET /v1/trainings/tr-1'
        ]));
  });

  test('SSE parser handles split UTF-8 and frames across transport chunks',
      () async {
    final bytes =
        utf8.encode('event: output\ndata: café ☕\n\nevent: done\ndata: {}\n\n');
    final events = await PredictionStreamEvent.decode(Stream.fromIterable(
      bytes.map((b) => [b]),
    )).toList();
    expect(events.first.data, 'café ☕');
    expect(events.last.event, 'done');
  });
}

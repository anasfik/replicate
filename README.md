# Replicate for Dart & Flutter

Community-maintained client for the Replicate HTTP API. Not an official Replicate SDK.

- Run community model versions and official models through the unified prediction endpoint, or use dedicated official-model and deployment prediction routes.
- Typed predictions, pagination, non-overlapping polling, synchronous request waits and SSE output streaming.
- Models, versions, collections, model examples and README, search, accounts, hardware, deployments, trainings, files, default webhook secret lookup.
- Instance-scoped credentials, injected HTTP clients, typed HTTP errors and deterministic no-network tests.

## Install

```sh
dart pub add replicate
# or
flutter pub add replicate
```

This branch proposes version 2.0.0 and requires Dart 3.3 or newer. It has not been published yet.

## Authentication and security

Use a Replicate API token from your **server or trusted CLI environment**.
Never ship the token inside a Flutter app, APK, web bundle, or public repository.
Replicate requests may incur charges; your backend must authorize the user,
validate input, allowlist permitted models/operations, and enforce quotas and
rate limits. The SDK does not globally retry mutation requests.

```dart
import 'dart:io';
import 'package:replicate/replicate.dart';

Future<void> main() async {
  final token = Platform.environment['REPLICATE_API_TOKEN'];
  if (token == null) throw StateError('Set REPLICATE_API_TOKEN.');
  final client = ReplicateClient(apiToken: token);
  try {
    final account = await client.account(); // Read-only.
    print(account['username']);
  } finally {
    client.close();
  }
}
```

For Flutter Web and shipped mobile apps use a **tokenless** client pointed at
your own authenticated backend API proxy:

```dart
final client = ReplicateClient.proxy(
  baseUri: Uri.parse('https://your-backend.example/replicate/v1/'),
  // Inject your own authenticated http.Client if your backend requires it.
);
```

A backend proxy is your server, not a public CORS relay. It must forward only
allowed routes, inject Replicate credentials on the server, rewrite paginated
continuation/stream URLs as appropriate and respond with the CORS policy your
app needs. Browsers cannot bypass a provider's CORS policy. The tokenless mode
does not configure or deploy that proxy for you.

## Predictions

A live prediction call below can incur charges.

```dart
final started = await client.predictions.create(
  version: 'black-forest-labs/flux-schnell',
  input: {'prompt': 'A mountain landscape'},
  waitSeconds: 20, // Prefer: wait=20; may still return in-progress.
  cancelAfter: '5m', // server-side deadline
);
final result = started.isTerminated
    ? started
    : await client.predictions.waitFor(started.id);
if (result.status == PredictionStatus.succeeded) {
  print(result.output);
} else {
  print(result.error);
}
```

Use an official model name `owner/name`, a qualified version
`owner/name:version_id`, or a full version ID. Other supported operations:

- `predictions.createForModel(modelOwner: ..., modelName: ..., input: ...)`
- `predictions.createForDeployment(deploymentOwner: ..., deploymentName: ..., input: ...)`
- `predictions.get(id: ...)`, `predictions.cancelPrediction(id: ...)`
- `predictions.list(createdAfter: ..., createdBefore: ..., source: ...)`
- Optional `webhook`, `webhookEventsFilter` (start/output/logs/completed).

Prediction output may be any JSON value. HTTP success is separate from a
failed prediction. In-flight and expired predictions can omit logs, metrics
or input; `dataRemoved` indicates removal. Save needed output data before
Replicate's retention window expires. `aborted` is terminal, like succeeded,
failed and canceled. A local polling timeout does **not** cancel the remote
prediction; use an explicit cancel or server deadline when appropriate.

```dart
final page = await client.predictions.list();
for (final prediction in page.results) {
  print(prediction.status);
}
if (page.hasNextPage) {
  final next = await page.next();
  print(next.results.length);
}
```

### Polling or true streaming

Polling is appropriate for statuses, logs and non-streaming models:

```dart
await for (final prediction in client.predictions.snapshots(id: predictionId)) {
  print(prediction.status);
}
```

For a model supporting server-sent events, create a prediction and use its
returned `urls.stream`. The older `stream: true` API flag is deprecated.

```dart
await for (final event in client.predictions.stream(prediction)) {
  switch (event.event) {
    case 'output':
      print(event.data);
      break;
    case 'error':
      print('Stream error: ${event.data}');
      break;
    case 'done':
      print('Stream closed: ${event.data}');
      break;
  }
}
```

The SSE stream emits output, error, and done events. Its text data is not
automatically treated as JSON; use `event.jsonData` only for JSON events.
The stream stops on done; an early EOF or provider timeout is reported
as an error. The SDK does not replay events or reconnect automatically. Progressive delivery on Flutter Web depends on an HTTP client and backend that stream response bodies without buffering (older `package:http` browser transports may buffer). Use a current Fetch-based transport for browser SSE.

## API coverage

The client wraps the paths and HTTP operations in the [public OpenAPI
schema](https://api.replicate.com/openapi.json) reviewed 2026-12-25: 26 paths and 36 HTTP operations. See [API coverage](doc/API_COVERAGE.md) for the exact route mapping and limitations.
Predictions, models, model versions and collections expose typed models;
other resources use JSON maps so provider-added fields are retained.

| Resource | Methods |
| --- | --- |
| Account | `account()` |
| Predictions | `create`, `createForModel`, `createForDeployment`, `get`, `list`, `cancel` / `cancelPrediction`, polling and SSE |
| Models | `list`, `create`, `get`, `update`, `deleteModel`, `examples`, `readme`, `versions`, `version`, `delete` (version) |
| Collections | `list`, `get` |
| Deployments | `list`, `create`, `get`, `update`, `delete` |
| Training | `list`, `create`, `get`, `cancel` |
| Files | `list`, `create` (multipart bytes), `get`, `delete`, `download` (signed URL) |
| Other | `hardware()`, `search(query, limit: ...)`, `defaultWebhookSecret()` |

File upload limit and expiry are controlled by the service. The byte-array
upload helper is suitable for files that fit in memory. Large output objects
should be downloaded/stored by your backend using provider-issued URLs.
The SDK does not yet provide a general webhook signature verifier or streaming
file upload/download API.

## Migration

The original `Replicate.apiKey` / `Replicate.instance` usage still works:

```dart
Replicate.apiKey = serverToken;
final prediction = await Replicate.instance.predictions.get(id: predictionId);
```

Prefer `ReplicateClient` for explicit client lifecycle, independent credentials,
proxy support and testing. `ReplicateException.statsCode` is preserved and
`statusCode` is its alias. Prediction objects now expose status, output and
timing fields even after creation. `cancel` keeps returning a JSON map;
`cancelPrediction` returns a typed prediction. The minimum Dart version
and HTTP dependency changed; new `PredictionStatus.aborted` and `unknown`
cases may require updating exhaustive switches.

## Development

```sh
dart pub get
dart format --output=none --set-exit-if-changed lib test
dart analyze
dart test
```

Tests inject mock HTTP responses and require no credential, network API call
or paid model invocation. For authoritative semantics see the official
[HTTP API](https://replicate.com/docs/reference/http),
[creation guide](https://replicate.com/docs/topics/predictions/create-a-prediction),
[lifecycle guide](https://replicate.com/docs/topics/predictions/lifecycle),
and [streaming guide](https://replicate.com/docs/topics/predictions/streaming).

[MIT License](LICENSE) · Maintained by [GWHYYY](https://gwhyyy.com) ·
[Report an issue](https://github.com/anasfik/replicate/issues)

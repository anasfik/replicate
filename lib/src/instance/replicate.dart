import 'package:http/http.dart' as http;

import '../exceptions/missing_api_key_exception.dart';
import '../network/builder/headers.dart';
import '../network/http_client.dart';
import '../utils/logger.dart';
import 'models/models.dart';
import 'predictions/predictions.dart';
import 'resources.dart';

/// Instance-scoped, dependency-injectable client for Dart and Flutter.
class ReplicateClient {
  final ReplicateHttpClient _http;

  ReplicateClient({
    required String apiToken,
    http.Client? httpClient,
    Uri? baseUri,
    Duration timeout = const Duration(seconds: 90),
  }) : _http = ReplicateHttpClient(
            apiToken: apiToken,
            client: httpClient,
            baseUri: baseUri,
            timeout: timeout);

  /// Connects to your own authenticated backend without a Replicate token.
  /// The backend must enforce user authorization/rate limits and forward only
  /// permitted operations. Configure CORS on that backend for Flutter Web.
  ReplicateClient.proxy({
    required Uri baseUri,
    http.Client? httpClient,
    Duration timeout = const Duration(seconds: 90),
  }) : _http = ReplicateHttpClient(
            client: httpClient, baseUri: baseUri, timeout: timeout);

  late final ReplicatePrediction predictions = ReplicatePrediction(_http);
  late final ReplicateModels models = ReplicateModels(_http);
  late final ReplicateCollections collections = ReplicateCollections(_http);
  late final ReplicateDeployments deployments = ReplicateDeployments(_http);
  late final ReplicateTrainings trainings = ReplicateTrainings(_http);
  late final ReplicateFiles files = ReplicateFiles(_http);

  Future<JsonObject> account() => _http.object('GET', ['account']);
  Future<List<JsonObject>> hardware() async =>
      (await _http.array(['hardware'])).cast<JsonObject>();
  Future<JsonObject> search(String query, {int? limit}) {
    if (query.trim().isEmpty) throw ArgumentError.value(query);
    if (limit != null && (limit < 1 || limit > 50)) {
      throw ArgumentError.value(limit);
    }
    return _http.object('GET', [
      'search'
    ], query: {
      'query': query,
      if (limit != null) 'limit': '$limit',
    });
  }

  Future<String> defaultWebhookSecret() async =>
      (await _http.object('GET', ['webhooks', 'default', 'secret']))['key']
          as String;

  /// Releases an internally owned HTTP client. An injected client remains
  /// caller-owned and must be closed by the caller.
  void close() => _http.close();
}

/// Compatibility facade for the original `Replicate.apiKey` / `instance`
/// API. New projects should prefer [ReplicateClient].
class Replicate {
  static Replicate? _instance;
  final ReplicateClient _client;

  static set apiKey(String apiKey) {
    if (apiKey.trim().isEmpty) {
      throw MissingApiKeyException('A non-empty API token is required.');
    }
    HeaderBuilder.apiKey = apiKey;
    final old = _instance;
    _instance = Replicate._(ReplicateClient(apiToken: apiKey));
    old?._client.close();
  }

  static Replicate get instance =>
      _instance ??
      (throw MissingApiKeyException(
          'Set Replicate.apiKey before accessing Replicate.instance.'));

  static set showLogs(bool newValue) => ReplicateLogger.isActive = newValue;

  ReplicatePrediction get predictions => _client.predictions;
  ReplicateModels get models => _client.models;
  ReplicateCollections get collections => _client.collections;
  ReplicateDeployments get deployments => _client.deployments;
  ReplicateTrainings get trainings => _client.trainings;
  ReplicateFiles get files => _client.files;

  Replicate._(this._client);
}

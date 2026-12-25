import 'dart:typed_data';

import '../models/collection/collection.dart';
import '../models/paginated.dart';
import '../network/http_client.dart';

/// Account, deployment, training, search, file and hardware resources return
/// JSON objects so additional API fields survive without SDK releases.
class ReplicateCollections {
  final ReplicateHttpClient _http;
  ReplicateCollections(this._http);

  Future<ModelsCollection> get(String slug) async => ModelsCollection.fromJson(
      await _http.object('GET', ['collections', slug]));

  Future<ReplicatePage<ModelsCollection>> list() async =>
      ReplicatePage.fromJson(await _http.object('GET', ['collections']),
          ModelsCollection.fromJson, _http);
}

class ReplicateDeployments {
  final ReplicateHttpClient _http;
  ReplicateDeployments(this._http);

  Future<ReplicatePage<JsonObject>> list() async => ReplicatePage.fromJson(
      await _http.object('GET', ['deployments']), (json) => json, _http);

  Future<JsonObject> get({required String owner, required String name}) =>
      _http.object('GET', ['deployments', owner, name]);

  Future<JsonObject> create({
    required String name,
    required String model,
    required String version,
    required String hardware,
    required int minInstances,
    required int maxInstances,
  }) =>
      _http.object('POST', [
        'deployments'
      ], body: {
        'name': name,
        'model': model,
        'version': version,
        'hardware': hardware,
        'min_instances': minInstances,
        'max_instances': maxInstances,
      });

  Future<JsonObject> update(
          {required String owner,
          required String name,
          String? version,
          String? hardware,
          int? minInstances,
          int? maxInstances}) =>
      _http.object('PATCH', [
        'deployments',
        owner,
        name
      ], body: {
        if (version != null) 'version': version,
        if (hardware != null) 'hardware': hardware,
        if (minInstances != null) 'min_instances': minInstances,
        if (maxInstances != null) 'max_instances': maxInstances,
      });

  Future<void> delete({required String owner, required String name}) =>
      _http.delete(['deployments', owner, name]);
}

class ReplicateTrainings {
  final ReplicateHttpClient _http;
  ReplicateTrainings(this._http);

  Future<ReplicatePage<JsonObject>> list() async => ReplicatePage.fromJson(
      await _http.object('GET', ['trainings']), (json) => json, _http);

  Future<JsonObject> get(String id) => _http.object('GET', ['trainings', id]);
  Future<JsonObject> cancel(String id) =>
      _http.object('POST', ['trainings', id, 'cancel']);

  Future<JsonObject> create({
    required String modelOwner,
    required String modelName,
    required String versionId,
    required String destination,
    required JsonObject input,
    String? webhook,
    List<String>? webhookEventsFilter,
  }) {
    if (webhookEventsFilter != null && webhook == null) {
      throw ArgumentError('webhookEventsFilter requires a webhook URL.');
    }
    return _http.object('POST', [
      'models',
      modelOwner,
      modelName,
      'versions',
      versionId,
      'trainings'
    ], body: {
      'destination': destination,
      'input': input,
      if (webhook != null) 'webhook': webhook,
      if (webhookEventsFilter != null)
        'webhook_events_filter': webhookEventsFilter,
    });
  }
}

class ReplicateFiles {
  final ReplicateHttpClient _http;
  ReplicateFiles(this._http);

  Future<ReplicatePage<JsonObject>> list() async => ReplicatePage.fromJson(
      await _http.object('GET', ['files']), (json) => json, _http);

  Future<JsonObject> get(String id) => _http.object('GET', ['files', id]);
  Future<void> delete(String id) => _http.delete(['files', id]);

  Future<JsonObject> create({
    required List<int> bytes,
    required String filename,
    String? contentType,
    JsonObject? metadata,
  }) =>
      _http.upload(
          bytes: bytes,
          filename: filename,
          contentType: contentType,
          metadata: metadata);

  /// Reads bytes from a signed API file download URL. The URL must already
  /// include any required signature, owner and expiry query values.
  Future<Uint8List> download(String signedUrl) =>
      _http.signedDownload(signedUrl);
}

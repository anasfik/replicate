import '../../base/models_base.dart';
import '../../models/collection/collection.dart';
import '../../models/model/model.dart';
import '../../models/model/version.dart';
import '../../models/paginated.dart';
import '../../models/predictions/prediction.dart';
import '../../network/http_client.dart';

class ReplicateModels implements ReplicateModelsBase {
  final ReplicateHttpClient _http;
  ReplicateModels([ReplicateHttpClient? transport])
      : _http = transport ?? ReplicateHttpClient.legacy();

  @override
  Future<ReplicateModel> get({
    required String modelOwner,
    required String modelName,
  }) async =>
      ReplicateModel.fromJson(
          await _http.object('GET', ['models', modelOwner, modelName]));

  Future<ReplicatePage<ReplicateModel>> list(
          {String? sortBy, String? sortDirection}) async =>
      ReplicatePage.fromJson(
          await _http.object('GET', [
            'models'
          ], query: {
            if (sortBy != null) 'sort_by': sortBy,
            if (sortDirection != null) 'sort_direction': sortDirection,
          }),
          ReplicateModel.fromJson,
          _http);

  Future<ReplicateModel> create({
    required String owner,
    required String name,
    required String visibility,
    required String hardware,
    String? description,
    String? githubUrl,
    String? paperUrl,
    String? licenseUrl,
    String? coverImageUrl,
  }) async =>
      ReplicateModel.fromJson(await _http.object('POST', [
        'models'
      ], body: {
        'owner': owner,
        'name': name,
        'visibility': visibility,
        'hardware': hardware,
        if (description != null) 'description': description,
        if (githubUrl != null) 'github_url': githubUrl,
        if (paperUrl != null) 'paper_url': paperUrl,
        if (licenseUrl != null) 'license_url': licenseUrl,
        if (coverImageUrl != null) 'cover_image_url': coverImageUrl,
      }));

  Future<ReplicateModel> update({
    required String modelOwner,
    required String modelName,
    required JsonObject changes,
  }) async =>
      ReplicateModel.fromJson(await _http
          .object('PATCH', ['models', modelOwner, modelName], body: changes));

  Future<void> deleteModel(
          {required String modelOwner, required String modelName}) =>
      _http.delete(['models', modelOwner, modelName]);

  @override
  Future<ModelsCollection> collection({required String collectionSlug}) async =>
      ModelsCollection.fromJson(
          await _http.object('GET', ['collections', collectionSlug]));

  @override
  Future<void> delete({
    required String modelOwner,
    required String modelName,
    required String versionId,
  }) =>
      _http.delete(['models', modelOwner, modelName, 'versions', versionId]);

  @override
  Future<ReplicateModelVersion> version({
    required String modelOwner,
    required String modelName,
    required String versionId,
  }) async =>
      ReplicateModelVersion.fromJson(await _http.object(
          'GET', ['models', modelOwner, modelName, 'versions', versionId]));

  Future<ReplicatePage<ReplicateModelVersion>> versions({
    required String modelOwner,
    required String modelName,
  }) async =>
      ReplicatePage.fromJson(
          await _http
              .object('GET', ['models', modelOwner, modelName, 'versions']),
          ReplicateModelVersion.fromJson,
          _http);

  Future<ReplicatePage<Prediction>> examples({
    required String modelOwner,
    required String modelName,
  }) async =>
      ReplicatePage.fromJson(
          await _http
              .object('GET', ['models', modelOwner, modelName, 'examples']),
          Prediction.fromJson,
          _http);

  Future<String> readme(
          {required String modelOwner, required String modelName}) =>
      _http.text(['models', modelOwner, modelName, 'readme']);
}

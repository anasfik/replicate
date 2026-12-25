import '../model/model.dart';

class ModelsCollection {
  /// The name of the collection.
  final String name;

  /// The slug of the collection.
  final String slug;

  /// The description of the collection.
  final String description;
  final String? fullDescription;

  /// The models list in the collection, as a [List] of [ReplicateModel].
  final List<ReplicateModel> models;

  ModelsCollection({
    required this.name,
    required this.slug,
    required this.description,
    required this.models,
    this.fullDescription,
  });

  factory ModelsCollection.fromJson(Map<String, dynamic> json) {
    return ModelsCollection(
      name: json['name'],
      slug: json['slug'],
      description: json['description'] as String? ?? '',
      fullDescription: json['full_description'] as String?,
      models: List.generate(
        (json['models'] as List? ?? const []).length,
        (index) => ReplicateModel.fromJson(json['models'][index]),
      ),
    );
  }
}

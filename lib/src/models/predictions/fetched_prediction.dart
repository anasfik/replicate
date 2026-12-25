import 'prediction.dart';

/// Backwards-compatible type returned by [ReplicatePrediction.get].
/// Creation now also exposes the status, output and timing fields.
class FetchedPrediction extends Prediction {
  const FetchedPrediction({
    required super.id,
    required super.version,
    required super.urls,
    required super.createdAt,
    required super.input,
    required super.error,
    required super.logs,
    required super.model,
    required super.completedAt,
    required super.metrics,
    required super.output,
    required super.startedAt,
    required super.status,
    super.deadline,
    super.dataRemoved,
    super.source,
    super.deployment,
    super.errorCode,
  });

  factory FetchedPrediction.fromJson(Map<String, dynamic> json) {
    final p = Prediction.fromJson(json);
    return FetchedPrediction(
      id: p.id,
      version: p.version,
      urls: p.urls,
      createdAt: p.createdAt,
      input: p.input,
      error: p.error,
      logs: p.logs,
      model: p.model,
      completedAt: p.completedAt,
      metrics: p.metrics,
      output: p.output,
      startedAt: p.startedAt,
      status: p.status,
      deadline: p.deadline,
      dataRemoved: p.dataRemoved,
      source: p.source,
      deployment: p.deployment,
      errorCode: p.errorCode,
    );
  }
}

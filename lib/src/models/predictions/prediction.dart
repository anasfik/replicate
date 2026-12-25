import 'package:equatable/equatable.dart';
import 'package:meta/meta.dart';

import '../../utils/enum.dart';
import 'sub_models/metrics.dart';
import 'sub_models/urls.dart';

export 'sub_models/urls.dart';

@immutable
class Prediction extends Equatable {
  final String id;
  final String version;
  final PredictionUrls urls;
  final DateTime createdAt;
  // Old clients expect a non-null input map; removed data is an empty map.
  final Map<String, dynamic> input;
  final String? error;
  final String? logs;
  final String model;
  final PredictionStatus status;
  final dynamic output;
  final Map<String, dynamic> metrics;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? deadline;
  final bool dataRemoved;
  final String? source;
  final String? deployment;
  final String? errorCode;

  const Prediction({
    required this.id,
    required this.version,
    required this.urls,
    required this.createdAt,
    required this.input,
    required this.error,
    required this.logs,
    required this.model,
    this.status = PredictionStatus.unknown,
    this.output,
    this.metrics = const {},
    this.startedAt,
    this.completedAt,
    this.deadline,
    this.dataRemoved = false,
    this.source,
    this.deployment,
    this.errorCode,
  });

  /// Replicate may omit metrics/logs while a prediction runs and remove input
  /// and output later. An output may be any JSON value, not just an object.
  factory Prediction.fromJson(Map<String, dynamic> json) {
    final input = json['input'];
    final metrics = json['metrics'];
    final urls = json['urls'];
    return Prediction(
      id: json['id'] as String,
      version: json['version'] as String? ?? '',
      model: json['model'] as String? ?? '',
      urls: PredictionUrls.fromJson(
          urls is Map<String, dynamic> ? urls : const {}),
      createdAt: DateTime.parse(json['created_at'] as String),
      input: input is Map<String, dynamic> ? Map.unmodifiable(input) : const {},
      error: json['error']?.toString(),
      logs: json['logs']?.toString(),
      status: PredictionStatus.fromResponseField(json['status'] as String?),
      output: json['output'],
      metrics: metrics is Map<String, dynamic>
          ? Map.unmodifiable(metrics)
          : const {},
      startedAt: _date(json['started_at']),
      completedAt: _date(json['completed_at']),
      deadline: _date(json['deadline']),
      dataRemoved: json['data_removed'] == true,
      source: json['source'] as String?,
      deployment: json['deployment'] as String?,
      errorCode: json['error_code'] as String?,
    );
  }

  static DateTime? _date(dynamic value) =>
      value is String ? DateTime.tryParse(value) : null;
  bool get isTerminated => status.isTerminal;
  PredictionMetrics get timing => PredictionMetrics.fromJson(metrics);

  @override
  List<Object?> get props => [
        id,
        version,
        urls,
        createdAt,
        input,
        error,
        logs,
        model,
        status,
        output,
        metrics,
        startedAt,
        completedAt,
        deadline,
        dataRemoved,
        source,
        deployment,
        errorCode
      ];
}

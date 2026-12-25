class PredictionMetrics {
  final double? predictTime;
  final double? totalTime;

  const PredictionMetrics({this.predictTime, this.totalTime});

  factory PredictionMetrics.fromJson(Map<String, dynamic> json) =>
      PredictionMetrics(
        predictTime: (json['predict_time'] as num?)?.toDouble(),
        totalTime: (json['total_time'] as num?)?.toDouble(),
      );

  @override
  String toString() =>
      'PredictionMetrics(predictTime: $predictTime, totalTime: $totalTime)';
  @override
  bool operator ==(Object other) =>
      other is PredictionMetrics &&
      other.predictTime == predictTime &&
      other.totalTime == totalTime;
  @override
  int get hashCode => Object.hash(predictTime, totalTime);
}

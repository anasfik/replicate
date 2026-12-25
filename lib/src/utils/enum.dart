enum PredictionStatus {
  starting,
  processing,
  succeeded,
  failed,
  canceled,
  aborted,
  unknown;

  bool get isTerminal =>
      this == succeeded ||
      this == failed ||
      this == canceled ||
      this == aborted;

  static PredictionStatus fromResponseField(String? status) {
    if (status == 'cancelled') return canceled;
    return PredictionStatus.values.firstWhere(
      (item) => item.name == status?.toLowerCase(),
      orElse: () => unknown,
    );
  }
}

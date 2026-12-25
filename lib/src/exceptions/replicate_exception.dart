/// An unsuccessful HTTP response from Replicate.
///
/// A successful HTTP response with a failed prediction is represented by a
/// prediction whose [status] is failed, not by this exception.
class ReplicateException implements Exception {
  final String message;
  final int statsCode;
  final String? retryAfter;
  final String? requestId;

  ReplicateException({
    required this.message,
    required this.statsCode,
    this.retryAfter,
    this.requestId,
  });

  /// Correctly spelled alias for the existing public field.
  int get statusCode => statsCode;

  @override
  String toString() =>
      'ReplicateException(statusCode: $statusCode, message: $message)';
}

import 'dart:developer' as dev;

/// Legacy logging toggle. No secrets, request payloads, response bodies or
/// signed URLs should be written by the SDK.
class ReplicateLogger {
  static bool _isActive = false;
  static set isActive(bool enabled) => _isActive = enabled;
  static void logRequest(String method, int status) {
    if (_isActive) dev.log('$method: $status', name: 'Replicate');
  }
}

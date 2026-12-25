import 'package:replicate/replicate.dart';

/// Compiled by CI to catch accidental Node/VM-only dependencies. Never makes
/// network calls; a real Flutter Web app must supply its authenticated proxy.
void main() {
  final client = ReplicateClient.proxy(
    baseUri: Uri.parse('https://example.invalid/replicate/v1/'),
  );
  client.close();
}

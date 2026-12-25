import 'dart:io';
import 'package:replicate/replicate.dart';

/// Read-only by default. Creating a paid prediction requires --run.
Future<void> main(List<String> args) async {
  final token = Platform.environment['REPLICATE_API_TOKEN'];
  if (token == null || token.isEmpty) {
    stderr.writeln(
        'Set REPLICATE_API_TOKEN in your local server/CLI environment.');
    exitCode = 2;
    return;
  }
  final client = ReplicateClient(apiToken: token);
  try {
    if (args.contains('--run')) {
      // Creating a prediction may incur charges. Never run this in tests.
      final prediction = await client.predictions.create(
        version: 'black-forest-labs/flux-schnell',
        input: {'prompt': 'A mountain landscape'},
        waitSeconds: 30,
      );
      final result = prediction.isTerminated
          ? prediction
          : await client.predictions.waitFor(prediction.id);
      stdout.writeln('Status: ${result.status.name}; output: ${result.output}');
    } else {
      final account = await client.account();
      stdout.writeln('Authenticated account: ${account['username']}');
    }
  } finally {
    client.close();
  }
}

import 'dart:convert';

/// A server-sent event. Output is deliberately kept as text because the
/// streaming model may emit arbitrary tokens or JSON fragments.
class PredictionStreamEvent {
  final String event;
  final String data;
  final String? id;
  const PredictionStreamEvent(
      {required this.event, required this.data, this.id});
  dynamic get jsonData => jsonDecode(data);

  /// Parse SSE frames including multi-line data, CRLF and comment lines.
  static Stream<PredictionStreamEvent> decode(Stream<List<int>> bytes) async* {
    var event = 'message';
    String? id;
    final data = <String>[];
    await for (final line
        in bytes.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.isEmpty) {
        if (data.isNotEmpty) {
          yield PredictionStreamEvent(
              event: event, data: data.join('\n'), id: id);
        }
        event = 'message';
        data.clear();
        continue;
      }
      if (line.startsWith(':408')) {
        throw const FormatException('Replicate SSE endpoint timed out (408).');
      }
      if (line.startsWith(':')) continue;
      final separator = line.indexOf(':');
      final field = separator < 0 ? line : line.substring(0, separator);
      var value = separator < 0 ? '' : line.substring(separator + 1);
      if (value.startsWith(' ')) value = value.substring(1);
      switch (field) {
        case 'event':
          event = value;
          break;
        case 'id':
          if (!value.contains('\u0000')) id = value;
          break;
        case 'data':
          data.add(value);
          break;
      }
    }
  }
}

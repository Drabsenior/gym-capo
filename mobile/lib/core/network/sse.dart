import 'dart:convert';

/// One Server-Sent Event: a name and its data.
class SseEvent {
  const SseEvent(this.event, this.data);
  final String event;
  final String data;

  @override
  String toString() => 'SseEvent($event, $data)';
}

/// Turns a byte stream in the text/event-stream format into events.
///
/// The format is plain text: `event:` and `data:` lines, with a blank line
/// ending each event. Bytes can arrive split anywhere, even in the middle
/// of a multi-byte emoji, so they're decoded and split into lines first.
Stream<SseEvent> decodeSse(Stream<List<int>> bytes) async* {
  var event = 'message';
  final data = StringBuffer();
  var hasData = false;

  // bind(), not stream.transform(): Dio hands over a Stream<Uint8List>, and
  // transform() checks the transformer against that exact type at runtime.
  await for (final line in const LineSplitter().bind(
    utf8.decoder.bind(bytes),
  )) {
    if (line.isEmpty) {
      if (hasData) yield SseEvent(event, data.toString());
      event = 'message';
      data.clear();
      hasData = false;
      continue;
    }
    if (line.startsWith(':')) continue; // a comment, used as a keep-alive

    final colon = line.indexOf(':');
    final field = colon < 0 ? line : line.substring(0, colon);
    var value = colon < 0 ? '' : line.substring(colon + 1);
    if (value.startsWith(' ')) value = value.substring(1);

    switch (field) {
      case 'event':
        event = value;
      case 'data':
        if (hasData) data.write('\n');
        data.write(value);
        hasData = true;
    }
  }
  if (hasData) yield SseEvent(event, data.toString());
}

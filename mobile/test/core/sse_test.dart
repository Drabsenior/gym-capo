import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_capo/core/network/sse.dart';

Stream<List<int>> chunks(List<List<int>> parts) => Stream.fromIterable(parts);

void main() {
  test('reads events and their data', () async {
    final events = await decodeSse(
      chunks([
        utf8.encode('event: tool\ndata: {"label":"Looking"}\n\n'),
        utf8.encode('event: delta\ndata: {"text":"Hi"}\n\n'),
      ]),
    ).toList();

    expect(events.map((e) => e.event), ['tool', 'delta']);
    expect(events.last.data, '{"text":"Hi"}');
  });

  test('copes with bytes split anywhere, even inside an emoji', () async {
    final bytes = utf8.encode('event: delta\ndata: {"text":"💪 up"}\n\n');
    final emojiStart = bytes.indexOf(0xF0);
    final events = await decodeSse(
      chunks([
        bytes.sublist(0, 4),
        bytes.sublist(4, emojiStart + 2), // half an emoji
        bytes.sublist(emojiStart + 2),
      ]),
    ).toList();

    expect(events.single.data, '{"text":"💪 up"}');
  });

  test(
    'joins multi-line data, skips comments, flushes the last event',
    () async {
      final events = await decodeSse(
        chunks([
          utf8.encode(
            ': keep-alive\n\nevent: done\ndata: line one\ndata: line two',
          ),
        ]),
      ).toList();

      expect(events.single.event, 'done');
      expect(events.single.data, 'line one\nline two');
    },
  );

  test('accepts the Stream<Uint8List> that Dio actually delivers', () async {
    final Stream<Uint8List> fromDio = Stream.value(
      Uint8List.fromList(utf8.encode('event: done\ndata: {}\n\n')),
    );
    expect((await decodeSse(fromDio).toList()).single.event, 'done');
  });
}

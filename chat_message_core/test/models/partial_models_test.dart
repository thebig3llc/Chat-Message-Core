import 'package:chat_message_core/chat_message_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  final reply = textMessage(id: 'reply');

  group('partial models JSON', () {
    test('PartialTextModel round-trips with nested values', () {
      final partial = PartialTextModel(
        previewData: preview,
        repliedMessage: reply,
        text: 'Hi',
      );

      for (final json in [partial.toJson(), throughJsonString(partial)]) {
        final restored = PartialTextModel.fromJson(json);

        expect(restored.text, 'Hi');
        expect(restored.previewData, preview);
        expect(restored.repliedMessage, reply);
      }
    });

    test('PartialImageModel round-trips', () {
      final partial = PartialImageModel(
        height: 10,
        name: 'a.png',
        repliedMessage: reply,
        size: 99,
        uri: 'file:///a.png',
        width: 20,
      );

      for (final json in [partial.toJson(), throughJsonString(partial)]) {
        final restored = PartialImageModel.fromJson(json);

        expect(restored.height, 10);
        expect(restored.name, 'a.png');
        expect(restored.repliedMessage, reply);
        expect(restored.size, 99);
        expect(restored.uri, 'file:///a.png');
        expect(restored.width, 20);
      }
    });

    test('PartialAudioModel round-trips and encodes duration in µs', () {
      const partial = PartialAudioModel(
        duration: Duration(milliseconds: 1500),
        mimeType: 'audio/aac',
        name: 'a.aac',
        size: 42,
        uri: 'file:///a.aac',
      );

      expect(partial.toJson()['duration'], 1500000);

      final restored = PartialAudioModel.fromJson(throughJsonString(partial));

      expect(restored.duration, const Duration(milliseconds: 1500));
      expect(restored.mimeType, 'audio/aac');
      expect(restored.name, 'a.aac');
      expect(restored.repliedMessage, isNull);
    });

    test('PartialVideoModel round-trips', () {
      const partial = PartialVideoModel(
        name: 'v.mp4',
        size: 7,
        uri: 'file:///v.mp4',
      );

      final restored = PartialVideoModel.fromJson(throughJsonString(partial));

      expect(restored.name, 'v.mp4');
      expect(restored.size, 7);
      expect(restored.uri, 'file:///v.mp4');
      expect(restored.height, isNull);
      expect(restored.width, isNull);
    });
  });
}

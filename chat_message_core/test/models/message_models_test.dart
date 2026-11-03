import 'package:chat_message_core/chat_message_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  final messages = <String, MessageModel>{
    'text': textMessage(),
    'image': imageMessage(),
    'audio': audioMessage(),
    'video': videoMessage(),
  };

  group('MessageModel subclasses', () {
    test('default to their own MessageType', () {
      expect(messages['text']!.type, MessageType.text);
      expect(messages['image']!.type, MessageType.image);
      expect(messages['audio']!.type, MessageType.audio);
      expect(messages['video']!.type, MessageType.video);
    });

    for (final MapEntry(key: name, value: message) in messages.entries) {
      group('$name copyWith', () {
        test('keeps every field when nothing is passed', () {
          expect(message.copyWith(), message);
        });

        test('keeps roomId when another field is updated', () {
          final updated = message.copyWith(status: Status.error);

          expect(updated.status, Status.error);
          expect(updated.roomId, 'room-1');
        });

        test('clears nullable fields when null is passed explicitly', () {
          final cleared = message.copyWith(
            createdAt: null,
            remoteId: null,
            repliedMessage: null,
            roomId: null,
            showStatus: null,
            status: null,
            updatedAt: null,
          );

          expect(cleared.createdAt, isNull);
          expect(cleared.remoteId, isNull);
          expect(cleared.repliedMessage, isNull);
          expect(cleared.roomId, isNull);
          expect(cleared.showStatus, isNull);
          expect(cleared.status, isNull);
          expect(cleared.updatedAt, isNull);
          expect(cleared.id, message.id);
          expect(cleared.author, message.author);
          expect(cleared.type, message.type);
        });
      });

      group('$name JSON', () {
        test('toJson nests plain maps', () {
          final json = message.toJson();

          expect(json['author'], isA<Map<String, dynamic>>());
          expect(json['type'], name);
        });

        test('round-trips directly through MessageModel.fromJson', () {
          final restored = MessageModel.fromJson(message.toJson());

          expect(restored, message);
          expect(restored.runtimeType, message.runtimeType);
        });

        test('round-trips through a JSON string', () {
          expect(MessageModel.fromJson(throughJsonString(message)), message);
        });
      });
    }

    test('specific copyWith fields are applied', () {
      final text = textMessage().copyWith(text: 'Edited') as TextMessageModel;
      final image = imageMessage().copyWith(width: null) as ImageMessageModel;
      final video = videoMessage().copyWith(height: 1) as VideoMessageModel;

      expect(text.text, 'Edited');
      expect(text.previewData, preview);
      expect(image.width, isNull);
      expect(image.height, 1080);
      expect(video.height, 1);
    });

    test('text copyWith clears previewData when null is passed', () {
      final cleared =
          textMessage().copyWith(previewData: null) as TextMessageModel;

      expect(cleared.previewData, isNull);
    });

    test('audio copyWith clears mimeType when null is passed', () {
      final cleared =
          audioMessage().copyWith(mimeType: null) as AudioMessageModel;

      expect(cleared.mimeType, isNull);
      expect(cleared.duration, const Duration(seconds: 12));
    });

    test('audio duration is encoded as microseconds', () {
      expect(audioMessage().toJson()['duration'], 12000000);
    });

    test('nested repliedMessage round-trips', () {
      final reply = textMessage(id: 'reply', repliedMessage: imageMessage());

      final direct = MessageModel.fromJson(reply.toJson());
      final viaString = MessageModel.fromJson(throughJsonString(reply));

      expect(direct, reply);
      expect(viaString, reply);
      expect(direct.repliedMessage, isA<ImageMessageModel>());
    });

    test('fromJson throws on an unknown type', () {
      final json = textMessage().toJson()..['type'] = 'sticker';

      expect(() => MessageModel.fromJson(json), throwsStateError);
    });

    test('type is part of equality and kept by copyWith', () {
      final custom = TextMessageModel(
        author: alice,
        id: 'm',
        text: 'x',
        type: MessageType.image,
      );
      final standard = TextMessageModel(author: alice, id: 'm', text: 'x');

      expect(custom, isNot(standard));
      expect(custom.copyWith().type, MessageType.image);
      expect(custom.copyWith(), custom);
    });

    test('image and video messages with identical fields are not equal', () {
      const image = ImageMessageModel(
        author: alice,
        id: 'm',
        name: 'f',
        size: 1,
        uri: 'u',
      );
      const video = VideoMessageModel(
        author: alice,
        id: 'm',
        name: 'f',
        size: 1,
        uri: 'u',
      );

      expect(image, isNot(video));
    });
  });

  group('fromPartial', () {
    final reply = textMessage(id: 'reply');

    test('text', () {
      final message = TextMessageModel.fromPartial(
        author: alice,
        id: 'm',
        partialText: PartialTextModel(
          previewData: preview,
          repliedMessage: reply,
          text: 'Hi',
        ),
        status: Status.sending,
      );

      expect(message.text, 'Hi');
      expect(message.previewData, preview);
      expect(message.repliedMessage, reply);
      expect(message.status, Status.sending);
      expect(message.type, MessageType.text);
    });

    test('image', () {
      final message = ImageMessageModel.fromPartial(
        author: alice,
        id: 'm',
        partialImage: PartialImageModel(
          height: 10,
          name: 'a.png',
          repliedMessage: reply,
          size: 99,
          uri: 'file:///a.png',
          width: 20,
        ),
      );

      expect(message.name, 'a.png');
      expect(message.size, 99);
      expect(message.uri, 'file:///a.png');
      expect(message.height, 10);
      expect(message.width, 20);
      expect(message.repliedMessage, reply);
      expect(message.type, MessageType.image);
    });

    test('audio', () {
      final message = AudioMessageModel.fromPartial(
        author: bob,
        id: 'm',
        partialAudio: const PartialAudioModel(
          duration: Duration(seconds: 3),
          mimeType: 'audio/aac',
          name: 'a.aac',
          size: 42,
          uri: 'file:///a.aac',
        ),
      );

      expect(message.duration, const Duration(seconds: 3));
      expect(message.mimeType, 'audio/aac');
      expect(message.name, 'a.aac');
      expect(message.type, MessageType.audio);
    });

    test('video', () {
      final message = VideoMessageModel.fromPartial(
        author: bob,
        id: 'm',
        partialVideo: const PartialVideoModel(
          name: 'v.mp4',
          size: 7,
          uri: 'file:///v.mp4',
        ),
      );

      expect(message.name, 'v.mp4');
      expect(message.height, isNull);
      expect(message.type, MessageType.video);
    });
  });
}

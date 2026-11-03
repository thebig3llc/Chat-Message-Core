import 'package:chat_message_core/chat_message_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  final room = Room(
    createdAt: 1,
    id: 'room-1',
    imageUrl: 'https://example.com/room.jpg',
    lastMessages: [textMessage(), imageMessage()],
    name: 'General',
    updatedAt: 2,
    users: const [alice, bob],
  );

  group('Room', () {
    group('copyWith', () {
      test('keeps every field when nothing is passed', () {
        expect(room.copyWith(), room);
      });

      test('replaces the fields that are passed', () {
        final updated = room.copyWith(name: 'Random', users: const [alice]);

        expect(updated.name, 'Random');
        expect(updated.users, const [alice]);
        expect(updated.id, room.id);
        expect(updated.lastMessages, room.lastMessages);
      });

      test('clears nullable fields when null is passed explicitly', () {
        final cleared = room.copyWith(
          createdAt: null,
          imageUrl: null,
          lastMessages: null,
          name: null,
          updatedAt: null,
        );

        expect(cleared.createdAt, isNull);
        expect(cleared.imageUrl, isNull);
        expect(cleared.lastMessages, isNull);
        expect(cleared.name, isNull);
        expect(cleared.updatedAt, isNull);
        expect(cleared.users, room.users);
      });
    });

    group('equality', () {
      test('includes lastMessages', () {
        final other = room.copyWith(lastMessages: [textMessage(id: 'other')]);

        expect(other, isNot(room));
      });

      test('treats null and empty lastMessages as different', () {
        expect(
          room.copyWith(lastMessages: null),
          isNot(room.copyWith(lastMessages: <MessageModel>[])),
        );
      });
    });

    group('JSON', () {
      test('round-trips directly through toJson/fromJson', () {
        final restored = Room.fromJson(room.toJson());

        expect(restored, room);
        expect(restored.lastMessages![1], isA<ImageMessageModel>());
      });

      test('round-trips through a JSON string', () {
        expect(Room.fromJson(throughJsonString(room)), room);
      });

      test('toJson nests plain maps', () {
        final json = room.toJson();

        expect(json['users'], everyElement(isA<Map<String, dynamic>>()));
        expect(json['lastMessages'], everyElement(isA<Map<String, dynamic>>()));
      });
    });
  });
}

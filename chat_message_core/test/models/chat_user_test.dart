import 'package:chat_message_core/chat_message_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  group('ChatUser', () {
    test('is equal when all fields match', () {
      const copy = ChatUser(
        id: 'alice',
        firstName: 'Alice',
        lastName: 'Smith',
        imageUrl: 'https://example.com/alice.jpg',
        createdAt: 1000,
      );

      expect(copy, alice);
      expect(copy.hashCode, alice.hashCode);
      expect(alice, isNot(bob));
    });

    group('copyWith', () {
      test('keeps every field when nothing is passed', () {
        expect(alice.copyWith(), alice);
      });

      test('replaces the fields that are passed', () {
        final updated = alice.copyWith(firstName: 'Alicia', id: 'alice-2');

        expect(updated.firstName, 'Alicia');
        expect(updated.id, 'alice-2');
        expect(updated.lastName, alice.lastName);
        expect(updated.imageUrl, alice.imageUrl);
        expect(updated.createdAt, alice.createdAt);
      });

      test('clears nullable fields when null is passed explicitly', () {
        final cleared = alice.copyWith(
          createdAt: null,
          firstName: null,
          imageUrl: null,
          lastName: null,
        );

        expect(cleared.createdAt, isNull);
        expect(cleared.firstName, isNull);
        expect(cleared.imageUrl, isNull);
        expect(cleared.lastName, isNull);
        expect(cleared.id, alice.id);
      });

      test('keeps the required id when null is passed', () {
        expect(alice.copyWith(id: null).id, alice.id);
      });
    });

    group('JSON', () {
      test('round-trips through toJson/fromJson', () {
        expect(ChatUser.fromJson(alice.toJson()), alice);
      });

      test('round-trips through a JSON string', () {
        expect(ChatUser.fromJson(throughJsonString(alice)), alice);
      });

      test('omitted optional fields decode as null', () {
        final user = ChatUser.fromJson({'id': 'x'});

        expect(user, const ChatUser(id: 'x'));
      });
    });
  });
}

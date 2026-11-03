import 'package:chat_message_core/chat_message_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  final functions = ChatCoreFunctions();

  const dateHeaderThreshold = 15 * 60 * 1000;
  const groupMessagesThreshold = 60 * 1000;

  // Local times avoid depending on the machine's timezone. June has no DST
  // transitions in common zones.
  int at(int day, int hour, [int minute = 0, int second = 0]) =>
      DateTime(2024, 6, day, hour, minute, second).millisecondsSinceEpoch;

  TextMessageModel text(String id, ChatUser author, int? createdAt) =>
      TextMessageModel(author: author, createdAt: createdAt, id: id, text: id);

  /// Runs calculateChatMessages with test defaults; [messages] newest first.
  (List<Object>, List<PreviewImage>) calculate(
    List<MessageModel> messages, {
    String Function(DateTime)? customDateHeaderText,
    bool isWeb = false,
    String? lastReadMessageId,
    bool showUserNames = false,
  }) {
    final result = functions.calculateChatMessages(
      messages,
      alice,
      customDateHeaderText: customDateHeaderText,
      dateHeaderThreshold: dateHeaderThreshold,
      groupMessagesThreshold: groupMessagesThreshold,
      isWeb: isWeb,
      lastReadMessageId: lastReadMessageId,
      showUserNames: showUserNames,
    );
    return (result[0] as List<Object>, result[1] as List<PreviewImage>);
  }

  DateHeader header(int createdAt) {
    final dateTime = DateTime.fromMillisecondsSinceEpoch(createdAt);
    return DateHeader(
      dateTime: dateTime,
      text: functions.formattedDateTimeRep(dateTime),
    );
  }

  MessageSpacer spacer(MessageModel message) =>
      MessageSpacer(height: 12, id: message.id);

  Map<String, Object> entry(
    MessageModel message, {
    bool nextMessageInGroup = false,
    bool showName = false,
    bool showStatus = true,
  }) => {
    'message': message,
    'nextMessageInGroup': nextMessageInGroup,
    'showName': showName,
    'showStatus': showStatus,
  };

  group('calculateChatMessages', () {
    test('returns empty lists for no messages', () {
      final (items, gallery) = calculate([]);

      expect(items, isEmpty);
      expect(gallery, isEmpty);
    });

    test('wraps a single message with a spacer and a date header', () {
      final message = text('m', alice, at(10, 10));

      final (items, _) = calculate([message]);

      expect(items, [spacer(message), entry(message), header(at(10, 10))]);
    });

    test('groups consecutive messages from the same author', () {
      final older = text('older', alice, at(10, 10));
      final newer = text('newer', alice, at(10, 10, 0, 30));

      final (items, _) = calculate([newer, older]);

      expect(items, [
        spacer(newer),
        entry(newer),
        entry(older, nextMessageInGroup: true),
        header(at(10, 10)),
      ]);
    });

    test('breaks the group when the author changes', () {
      final older = text('older', alice, at(10, 10));
      final newer = text('newer', bob, at(10, 10, 0, 30));

      final (items, _) = calculate([newer, older]);

      expect(items, [
        spacer(newer),
        entry(newer),
        spacer(older),
        entry(older),
        header(at(10, 10)),
      ]);
    });

    test('breaks the group after groupMessagesThreshold', () {
      final older = text('older', alice, at(10, 10));
      final newer = text('newer', alice, at(10, 10, 5));

      final (items, _) = calculate([newer, older]);

      expect(items, [
        spacer(newer),
        entry(newer),
        spacer(older),
        entry(older),
        header(at(10, 10)),
      ]);
    });

    test('adds a date header when the day changes', () {
      final older = text('older', alice, at(10, 23, 59));
      final newer = text('newer', alice, at(11, 0, 1));

      final (items, _) = calculate([newer, older]);

      expect(items, [
        spacer(newer),
        entry(newer),
        header(at(11, 0, 1)),
        spacer(older),
        entry(older),
        header(at(10, 23, 59)),
      ]);
    });

    test('adds a date header after dateHeaderThreshold on the same day', () {
      final older = text('older', alice, at(10, 10));
      final newer = text('newer', alice, at(10, 10, 20));

      final (items, _) = calculate([newer, older]);

      expect(items.whereType<DateHeader>(), [
        header(at(10, 10, 20)),
        header(at(10, 10)),
      ]);
    });

    test('skips date headers and grouping for messages without createdAt', () {
      final older = text('older', alice, null);
      final newer = text('newer', alice, null);

      final (items, _) = calculate([newer, older]);

      expect(items, [spacer(newer), entry(newer), spacer(older), entry(older)]);
    });

    test('uses customDateHeaderText', () {
      final (items, _) = calculate([
        text('m', alice, at(10, 10)),
      ], customDateHeaderText: (dateTime) => 'Day ${dateTime.day}');

      expect(items.whereType<DateHeader>().single.text, 'Day 10');
    });

    group('unread header', () {
      test('is placed above the first unread message', () {
        final read = text('read', alice, at(10, 10));
        final unread = text('unread', alice, at(10, 10, 0, 30));

        final (items, _) = calculate([unread, read], lastReadMessageId: 'read');

        expect(items, [
          spacer(unread),
          entry(unread),
          const UnreadHeaderData(marginTop: 8),
          spacer(read),
          entry(read),
          header(at(10, 10)),
        ]);
      });

      test('has no top margin when a date header comes right before it', () {
        final read = text('read', alice, at(10, 10));
        final unread = text('unread', alice, at(11, 10));

        final (items, _) = calculate([unread, read], lastReadMessageId: 'read');

        expect(items[2], const UnreadHeaderData(marginTop: 0));
        expect(items[3], header(at(11, 10)));
      });

      test('is not added when the newest message is the last read one', () {
        final older = text('older', alice, at(10, 10));
        final newest = text('newest', alice, at(10, 10, 0, 30));

        final (items, _) = calculate([
          newest,
          older,
        ], lastReadMessageId: 'newest');

        expect(items.whereType<UnreadHeaderData>(), isEmpty);
      });
    });

    group('showName', () {
      List<bool> showNames(List<Object> items) => [
        for (final item in items.whereType<Map<String, Object>>())
          item['showName']! as bool,
      ];

      test("is set only on the first text of another user's group", () {
        final first = text('first', bob, at(10, 10));
        final second = text('second', bob, at(10, 10, 0, 30));
        final mine = text('mine', alice, at(10, 10, 1));

        final (items, _) = calculate([
          mine,
          second,
          first,
        ], showUserNames: true);

        // Newest first: mine, second, first.
        expect(showNames(items), [false, false, true]);
      });

      test('moves to the next text when the group starts with media', () {
        final photo = imageMessage(id: 'photo', author: bob);
        final caption = text('caption', bob, photo.createdAt! + 1000);

        final (items, _) = calculate([caption, photo], showUserNames: true);

        expect(showNames(items), [true, false]);
      });

      test('is never set when showUserNames is false', () {
        final (items, _) = calculate([
          text('m', bob, at(10, 10)),
        ], showUserNames: false);

        expect(showNames(items), [false]);
      });
    });

    test('uses the message showStatus, defaulting to true', () {
      final hidden = TextMessageModel(
        author: alice,
        createdAt: at(10, 10),
        id: 'hidden',
        showStatus: false,
        text: 'x',
      );

      final (items, _) = calculate([hidden]);

      expect(items[1], entry(hidden, showStatus: false));
    });

    group('gallery', () {
      final remote = imageMessage(
        id: 'remote',
        createdAt: at(10, 10),
        uri: 'https://example.com/a.jpg',
      );
      final blob = imageMessage(
        id: 'blob',
        createdAt: at(10, 11),
        uri: 'blob:https://example.com/123',
      );
      final local = imageMessage(
        id: 'local',
        createdAt: at(10, 12),
        uri: '/tmp/c.jpg',
      );
      final messages = <MessageModel>[
        local,
        text('t', alice, at(10, 11, 30)),
        blob,
        remote,
      ];

      test('collects every image, oldest first', () {
        final (_, gallery) = calculate(messages);

        expect(gallery, const [
          PreviewImage(id: 'remote', uri: 'https://example.com/a.jpg'),
          PreviewImage(id: 'blob', uri: 'blob:https://example.com/123'),
          PreviewImage(id: 'local', uri: '/tmp/c.jpg'),
        ]);
      });

      test('on web, keeps only http and blob images', () {
        final (_, gallery) = calculate(messages, isWeb: true);

        expect(gallery.map((image) => image.id), ['remote', 'blob']);
      });
    });
  });
}

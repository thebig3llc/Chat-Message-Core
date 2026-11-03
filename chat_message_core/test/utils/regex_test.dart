import 'package:chat_message_core/chat_message_core.dart';
import 'package:test/test.dart';

void main() {
  group('ChatCoreRegex', () {
    test('regexEmail', () {
      final email = RegExp(ChatCoreRegex.regexEmail);

      expect(email.hasMatch('first.last+tag@sub.example.co.uk'), isTrue);
      expect(email.stringMatch('mail me@example.com now'), 'me@example.com');
      expect(email.hasMatch('me@localhost'), isFalse);
      expect(email.hasMatch('no email here'), isFalse);
    });

    test('regexLink', () {
      final link = RegExp(ChatCoreRegex.regexLink, caseSensitive: false);

      expect(
        link.stringMatch('visit https://flutter.dev/docs now'),
        'https://flutter.dev/docs',
      );
      expect(link.stringMatch('go to www.example.com'), 'www.example.com');
      expect(link.stringMatch('see example.com.'), 'example.com');
      expect(link.hasMatch('hello world'), isFalse);
    });

    test('regexImageContentType', () {
      final image = RegExp(ChatCoreRegex.regexImageContentType);

      expect(image.hasMatch('image/png'), isTrue);
      expect(image.hasMatch('text/html; charset=utf-8'), isFalse);
      expect(image.hasMatch('application/x-apple-diskimage'), isFalse);
      expect(image.hasMatch('application/x-iso9660-image'), isFalse);
    });

    test('urlRegex captures text before and the URL', () {
      final match = ChatCoreRegex.urlRegex.firstMatch(
        'see https://example.com/a?b=1 here',
      );

      expect(match?.group(1), 'see ');
      expect(match?.group(2), 'https://example.com/a?b=1');
      expect(
        ChatCoreRegex.urlRegex.firstMatch('www.example.com')?.group(2),
        'www.example.com',
      );
      expect(ChatCoreRegex.urlRegex.hasMatch('example.com'), isFalse);
    });

    test('looseUrlRegex also matches bare domains', () {
      expect(
        ChatCoreRegex.looseUrlRegex.firstMatch('go example.com')?.group(2),
        'example.com',
      );
      expect(ChatCoreRegex.looseUrlRegex.hasMatch('no links'), isFalse);
    });

    test('protocolIdentifierRegex', () {
      final protocol = ChatCoreRegex.protocolIdentifierRegex;

      expect(protocol.hasMatch('https://example.com'), isTrue);
      expect(protocol.hasMatch('HTTP://example.com'), isTrue);
      expect(protocol.hasMatch('ftp://example.com'), isFalse);
      expect(protocol.hasMatch('www.example.com'), isFalse);
    });
  });
}

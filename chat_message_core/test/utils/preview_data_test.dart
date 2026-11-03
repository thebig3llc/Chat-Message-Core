import 'dart:async';
import 'dart:convert';

import 'package:chat_message_core/chat_message_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  late List<http.Request> requests;

  setUp(() => requests = []);

  /// Calls getPreviewData with every HTTP request routed to [respond].
  /// No test in this file touches the real network.
  Future<PreviewData> fetch(
    String text, {
    FutureOr<http.Response> Function(http.Request request)? respond,
    Future<({double height, double width})> Function(String url)?
    imageSizeResolver,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? proxy,
    Duration? requestTimeout,
    String? userAgent,
  }) {
    return http.runWithClient(
      () => ChatCoreFunctions().getPreviewData(
        text,
        imageSizeResolver: imageSizeResolver,
        onError: onError,
        proxy: proxy,
        requestTimeout: requestTimeout,
        userAgent: userAgent,
      ),
      () => MockClient((request) async {
        requests.add(request);
        if (respond == null) {
          throw StateError('Unexpected request to ${request.url}');
        }
        return respond(request);
      }),
    );
  }

  http.Response bytes(
    List<int> body, {
    String? contentType,
    int statusCode = 200,
  }) => http.Response.bytes(
    body,
    statusCode,
    headers: {'content-type': ?contentType},
  );

  http.Response html(String body, {int statusCode = 200}) => bytes(
    utf8.encode(body),
    contentType: 'text/html; charset=utf-8',
    statusCode: statusCode,
  );

  group('getPreviewData', () {
    test(
      'returns empty data without a request when there is no link',
      () async {
        expect(await fetch('just some words'), const PreviewData());
        expect(requests, isEmpty);
      },
    );

    test('ignores email addresses', () async {
      expect(await fetch('write to me@example.com'), const PreviewData());
      expect(requests, isEmpty);
    });

    test('parses Open Graph title, description and image', () async {
      final data = await fetch(
        'look at https://example.com',
        respond: (_) => html('''
<html><head>
<meta property="og:title" content=" OG Title ">
<meta property="og:description" content="OG description">
<meta property="og:image" content="https://example.com/og.png">
</head><body></body></html>'''),
      );

      expect(
        data,
        const PreviewData(
          description: 'OG description',
          image: PreviewDataImage(
            height: 0,
            url: 'https://example.com/og.png',
            width: 0,
          ),
          link: 'https://example.com',
          title: 'OG Title',
        ),
      );
      expect(requests.single.url, Uri.parse('https://example.com'));
    });

    test('prefers <title> and falls back to meta name="description"', () async {
      final data = await fetch(
        'https://example.com',
        respond: (_) => html('''
<html><head>
<title>Page Title</title>
<meta property="og:title" content="OG Title">
<meta name="description" content="Plain description">
</head></html>'''),
      );

      expect(data.title, 'Page Title');
      expect(data.description, 'Plain description');
      expect(data.image, isNull);
    });

    test('adds https:// to links without a scheme', () async {
      final data = await fetch(
        'see example.com',
        respond: (_) => html('<title>x</title>'),
      );

      expect(requests.single.url, Uri.parse('https://example.com'));
      expect(data.link, 'https://example.com');
    });

    group('image URLs from <img>', () {
      Future<String?> imageUrlFor(String src) async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => html('<body><img src="$src"></body>'),
        );
        return data.image?.url;
      }

      test('resolves root-relative paths', () async {
        expect(
          await imageUrlFor('/img/a.png'),
          'https://example.com/img/a.png',
        );
      });

      test('resolves relative paths', () async {
        expect(await imageUrlFor('img/a.png'), 'https://example.com/img/a.png');
      });

      test('resolves protocol-relative URLs', () async {
        expect(
          await imageUrlFor('//cdn.example.com/a.png'),
          'https://cdn.example.com/a.png',
        );
      });

      test('skips data, svg and gif images', () async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => html('''
<body>
<img src="data:image/png;base64,AAAA">
<img src="/logo.svg">
<img src="/spinner.gif">
<img src="/photo.jpg">
</body>'''),
        );

        expect(data.image?.url, 'https://example.com/photo.jpg');
      });
    });

    test('uses imageSizeResolver and picks the largest image', () async {
      const sizes = {
        'https://example.com/small.png': (height: 10.0, width: 10.0),
        'https://example.com/large.png': (height: 50.0, width: 100.0),
      };

      final data = await fetch(
        'https://example.com',
        respond: (_) => html('''
<head>
<meta property="og:image" content="https://example.com/small.png">
<meta property="og:image" content="https://example.com/large.png">
</head>'''),
        imageSizeResolver: (url) async => sizes[url]!,
      );

      expect(
        data.image,
        const PreviewDataImage(
          height: 50,
          url: 'https://example.com/large.png',
          width: 100,
        ),
      );
    });

    test('returns an image-only preview for image content types', () async {
      final data = await fetch(
        'https://example.com/pic.png',
        // PNG signature: not valid UTF-8, like any real image body.
        respond: (_) => http.Response.bytes(
          [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
          200,
          headers: {'content-type': 'image/png'},
        ),
        imageSizeResolver: (_) async => (height: 3.0, width: 4.0),
      );

      expect(
        data,
        const PreviewData(
          image: PreviewDataImage(
            height: 3,
            url: 'https://example.com/pic.png',
            width: 4,
          ),
          link: 'https://example.com/pic.png',
        ),
      );
    });

    group('proxy', () {
      const proxy = 'https://proxy.test/?u=';

      test('prefixes the request and image URLs but not the link', () async {
        final data = await fetch(
          'https://example.com',
          proxy: proxy,
          respond: (_) => html(
            '<meta property="og:image" content="https://example.com/og.png">',
          ),
        );

        expect(
          requests.single.url.toString(),
          'https://proxy.test/?u=https://example.com',
        );
        expect(data.link, 'https://example.com');
        expect(
          data.image?.url,
          'https://proxy.test/?u=https://example.com/og.png',
        );
      });

      test('prefixes the first of several images without a resolver', () async {
        final data = await fetch(
          'https://example.com',
          proxy: proxy,
          respond: (_) => html('''
<meta property="og:image" content="https://example.com/a.png">
<meta property="og:image" content="https://example.com/b.png">'''),
        );

        expect(
          data.image?.url,
          'https://proxy.test/?u=https://example.com/a.png',
        );
      });

      test('prefixes a direct image URL but not the link', () async {
        final data = await fetch(
          'https://example.com/pic.png',
          proxy: proxy,
          respond: (_) => bytes([0x89, 0x50], contentType: 'image/png'),
        );

        expect(data.link, 'https://example.com/pic.png');
        expect(
          data.image?.url,
          'https://proxy.test/?u=https://example.com/pic.png',
        );
      });
    });

    test('sends the default user agent', () async {
      await fetch('https://example.com', respond: (_) => html(''));

      expect(requests.single.headers['User-Agent'], 'WhatsApp/2');
    });

    test('sends a custom user agent', () async {
      await fetch(
        'https://example.com',
        respond: (_) => html(''),
        userAgent: 'TestBot/1.0',
      );

      expect(requests.single.headers['User-Agent'], 'TestBot/1.0');
    });

    test('returns only the link when the request fails', () async {
      final data = await fetch(
        'https://example.com',
        respond: (_) => throw http.ClientException('connection refused'),
      );

      expect(data, const PreviewData(link: 'https://example.com'));
    });

    test('returns only the link when the request times out', () async {
      final data = await fetch(
        'https://example.com',
        requestTimeout: const Duration(milliseconds: 20),
        respond: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 200));
          return html('<title>too late</title>');
        },
      );

      expect(data, const PreviewData(link: 'https://example.com'));
    });

    test('returns only the link for non-2xx responses', () async {
      final errors = <Object>[];

      final data = await fetch(
        'https://example.com/missing',
        onError: (error, _) => errors.add(error),
        respond: (_) => html('<title>404 Not Found</title>', statusCode: 404),
      );

      expect(data, const PreviewData(link: 'https://example.com/missing'));
      expect(
        errors.single,
        isA<http.ClientException>().having(
          (e) => e.message,
          'message',
          'HTTP 404',
        ),
      );
    });

    group('content types', () {
      test('returns only the link for non-HTML content', () async {
        final data = await fetch(
          'https://example.com/report.pdf',
          respond: (_) => bytes([
            0x25,
            0x50,
            0x44,
            0x46,
            0xE2,
          ], contentType: 'application/pdf'),
        );

        expect(data, const PreviewData(link: 'https://example.com/report.pdf'));
      });

      test(
        'does not treat types that merely contain "image" as images',
        () async {
          final data = await fetch(
            'https://example.com/app.dmg',
            respond: (_) => bytes([
              0x78,
              0x01,
            ], contentType: 'application/x-apple-diskimage'),
          );

          expect(data, const PreviewData(link: 'https://example.com/app.dmg'));
        },
      );

      for (final type in ['image/svg+xml', 'image/gif']) {
        test('skips direct $type links like og:image does', () async {
          final data = await fetch(
            'https://example.com/file',
            respond: (_) => bytes([0x47, 0x49, 0x46], contentType: type),
          );

          expect(data, const PreviewData(link: 'https://example.com/file'));
        });
      }

      test('parses HTML when the content-type header is missing', () async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => bytes(utf8.encode('<title>No header</title>')),
        );

        expect(data.title, 'No header');
      });

      test('never downloads the body of a direct image link', () async {
        var bodyCancelled = false;
        // A body that never ends: reading it would hit the timeout.
        final body = StreamController<List<int>>(
          onCancel: () => bodyCancelled = true,
        );

        final data = await http.runWithClient(
          () => ChatCoreFunctions().getPreviewData(
            'https://example.com/huge.jpg',
            requestTimeout: const Duration(seconds: 2),
          ),
          () => MockClient.streaming(
            (request, _) async => http.StreamedResponse(
              body.stream,
              200,
              headers: {'content-type': 'image/jpeg'},
            ),
          ),
        );

        expect(bodyCancelled, isTrue);
        expect(data.image?.url, 'https://example.com/huge.jpg');
      });
    });

    group('charsets', () {
      test('decodes a <meta charset> Latin-1 page', () async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => bytes(
            latin1.encode('<meta charset="iso-8859-1"><title>Café</title>'),
            contentType: 'text/html',
          ),
        );

        expect(
          data,
          const PreviewData(link: 'https://example.com', title: 'Café'),
        );
      });

      test('keeps the link for ASCII-only Latin-1 pages', () async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => bytes(
            latin1.encode('<meta charset="iso-8859-1"><title>Cafe</title>'),
            contentType: 'text/html',
          ),
        );

        expect(
          data,
          const PreviewData(link: 'https://example.com', title: 'Cafe'),
        );
      });

      test('uses the content-type header charset', () async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => bytes(
            latin1.encode('<title>Café</title>'),
            contentType: 'text/html; charset=ISO-8859-1',
          ),
        );

        expect(data.title, 'Café');
      });

      test('reads the charset from <meta http-equiv>', () async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => bytes(
            latin1.encode(
              '<meta http-equiv="Content-Type" '
              'content="text/html; charset=iso-8859-1"><title>Café</title>',
            ),
            contentType: 'text/html',
          ),
        );

        expect(data.title, 'Café');
      });

      test('tolerates malformed UTF-8 when no charset is declared', () async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => bytes([
            ...utf8.encode('<title>Caf'),
            0xE9,
            ...utf8.encode('</title>'),
          ], contentType: 'text/html'),
        );

        expect(data.title, 'Caf�');
        expect(data.link, 'https://example.com');
      });

      test('returns only the link for unsupported charsets', () async {
        final data = await fetch(
          'https://example.com',
          respond: (_) => bytes(
            utf8.encode('<meta charset="shift_jis"><title>x</title>'),
            contentType: 'text/html',
          ),
        );

        expect(data, const PreviewData(link: 'https://example.com'));
      });
    });

    group('onError', () {
      test('receives request failures', () async {
        final errors = <Object>[];

        await fetch(
          'https://example.com',
          onError: (error, _) => errors.add(error),
          respond: (_) => throw http.ClientException('connection refused'),
        );

        expect(errors.single, isA<http.ClientException>());
      });

      test(
        'receives imageSizeResolver errors and keeps partial data',
        () async {
          final errors = <Object>[];

          final data = await fetch(
            'https://example.com',
            imageSizeResolver: (_) async => throw StateError('decode failed'),
            onError: (error, _) => errors.add(error),
            respond: (_) => html('''
<title>Partial</title>
<meta property="og:image" content="https://example.com/og.png">'''),
          );

          expect(errors.single, isA<StateError>());
          expect(
            data,
            const PreviewData(link: 'https://example.com', title: 'Partial'),
          );
        },
      );

      test('is not called on success', () async {
        final errors = <Object>[];

        await fetch(
          'https://example.com',
          onError: (error, _) => errors.add(error),
          respond: (_) => html('<title>ok</title>'),
        );

        expect(errors, isEmpty);
      });
    });
  });
}

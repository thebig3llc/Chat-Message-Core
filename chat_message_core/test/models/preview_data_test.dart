import 'package:chat_message_core/chat_message_core.dart';
import 'package:test/test.dart';

import '../support/fixtures.dart';

void main() {
  group('PreviewData', () {
    test('copyWith keeps every field when nothing is passed', () {
      expect(preview.copyWith(), preview);
    });

    test('copyWith clears nullable fields when null is passed explicitly', () {
      final cleared = preview.copyWith(image: null, title: null);

      expect(cleared.image, isNull);
      expect(cleared.title, isNull);
      expect(cleared.description, preview.description);
      expect(cleared.link, preview.link);
    });

    test('round-trips directly through toJson/fromJson', () {
      expect(PreviewData.fromJson(preview.toJson()), preview);
    });

    test('round-trips through a JSON string', () {
      expect(PreviewData.fromJson(throughJsonString(preview)), preview);
    });

    test('toJson nests the image as a plain map', () {
      expect(preview.toJson()['image'], {
        'height': 630.0,
        'url': 'https://example.com/og.png',
        'width': 1200.0,
      });
    });
  });

  group('PreviewDataImage', () {
    test('is equal when url and dimensions match', () {
      const a = PreviewDataImage(height: 1, url: 'u', width: 2);

      expect(a, const PreviewDataImage(height: 1, url: 'u', width: 2));
      expect(a, isNot(const PreviewDataImage(height: 1, url: 'u', width: 3)));
    });

    test('decodes integer dimensions as doubles', () {
      final image = PreviewDataImage.fromJson({
        'height': 1,
        'url': 'u',
        'width': 2,
      });

      expect(image.height, isA<double>());
      expect(image, const PreviewDataImage(height: 1, url: 'u', width: 2));
    });
  });
}

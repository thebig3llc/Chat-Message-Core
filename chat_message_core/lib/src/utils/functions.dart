import 'dart:math';
import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:intl/intl.dart';

import '../models/message.dart';
import '../models/image_message.dart';
import '../models/chat_user.dart';
import '../enums/message_type.dart';
import '../models/date_header.dart';
import '../models/message_spacer.dart';
import '../models/preview_image.dart';
import '../models/unread_header_data.dart';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as parser;
import 'package:http/http.dart' as http;

import 'regex.dart';
import '../models/preview_data.dart';

class ChatCoreFunctions {
  /// Converts byte size to human-readable format with appropriate units (B, kB, MB, GB, etc.).
  /// Uses binary calculation (1024-based) for accurate file size representation.
  String formatBytes(int size, [int fractionDigits = 2]) {
    if (size <= 0) return '0 B';
    final multiple = (log(size) / log(1024)).floor();
    return '${(size / pow(1024, multiple)).toStringAsFixed(fractionDigits)} ${['B', 'kB', 'MB', 'GB', 'TB', 'PB', 'EB', 'ZB', 'YB'][multiple]}';
  }

  /// Extracts user initials from first and last name for avatar display.
  /// Returns up to 2 uppercase letters, prioritizing first name, then last name.
  String getUserInitials(ChatUser user) {
    var initials = '';

    final firstName = user.firstName;
    if (firstName != null && firstName.isNotEmpty) {
      initials += firstName[0].toUpperCase();
    }

    final lastName = user.lastName;
    if (lastName != null && lastName.isNotEmpty) {
      initials += lastName[0].toUpperCase();
    }

    return initials.trim();
  }

  /// Combines user's first and last name into a single display string.
  /// Handles null values gracefully and trims extra whitespace.
  String getUserName(ChatUser user) {
    return '${user.firstName ?? ''} ${user.lastName ?? ''}'.trim();
  }

  /// Formats datetime for display as date dividers in chat history.
  /// Shows only time for today's messages, full date and time for older messages.
  /// Supports custom date/time formats and localization.
  String formattedDateTimeRep(
    DateTime dateTime, {
    DateFormat? dateFormat,
    String? dateLocale,
    DateFormat? timeFormat,
  }) {
    final formattedDate = dateFormat != null
        ? dateFormat.format(dateTime)
        : DateFormat.MMMd(dateLocale).format(dateTime);
    final formattedTime = timeFormat != null
        ? timeFormat.format(dateTime)
        : DateFormat.Hm(dateLocale).format(dateTime);
    final localDateTime = dateTime.toLocal();
    final now = DateTime.now();

    if (localDateTime.day == now.day &&
        localDateTime.month == now.month &&
        localDateTime.year == now.year) {
      return formattedTime;
    }

    return '$formattedDate, $formattedTime';
  }

  /// Core function that transforms raw messages into a complete chat display structure.
  /// Adds date headers, message spacers, unread indicators, and builds image gallery.
  /// Handles message grouping, user name display logic, and chronological organization.
  List<Object> calculateChatMessages(
    List<MessageModel> messages,
    ChatUser user, {
    String Function(DateTime)? customDateHeaderText,
    DateFormat? dateFormat,
    required int dateHeaderThreshold,
    bool dateIsUtc = false,
    String? dateLocale,
    required int groupMessagesThreshold,
    bool isWeb = false,
    String? lastReadMessageId,
    required bool showUserNames,
    DateFormat? timeFormat,
  }) {
    final chatMessages = <Object>[];
    final gallery = <PreviewImage>[];

    var shouldShowName = false;

    for (var i = messages.length - 1; i >= 0; i--) {
      final isFirst = i == messages.length - 1;
      final isLast = i == 0;
      final message = messages[i];
      final messageHasCreatedAt = message.createdAt != null;
      final nextMessage = isLast ? null : messages[i - 1];
      final nextMessageHasCreatedAt = nextMessage?.createdAt != null;
      final nextMessageSameAuthor = message.author.id == nextMessage?.author.id;
      final notMyMessage = message.author.id != user.id;

      var nextMessageDateThreshold = false;
      var nextMessageDifferentDay = false;
      var nextMessageInGroup = false;
      var showName = false;

      if (showUserNames) {
        final previousMessage = isFirst ? null : messages[i + 1];

        final isFirstInGroup =
            notMyMessage &&
            ((message.author.id != previousMessage?.author.id) ||
                (messageHasCreatedAt &&
                    previousMessage?.createdAt != null &&
                    message.createdAt! - previousMessage!.createdAt! >
                        groupMessagesThreshold));

        if (isFirstInGroup) {
          shouldShowName = false;
          if (message.type == MessageType.text) {
            showName = true;
          } else {
            shouldShowName = true;
          }
        }

        if (message.type == MessageType.text && shouldShowName) {
          showName = true;
          shouldShowName = false;
        }
      }

      if (messageHasCreatedAt && nextMessageHasCreatedAt) {
        nextMessageDateThreshold =
            nextMessage!.createdAt! - message.createdAt! >= dateHeaderThreshold;

        nextMessageDifferentDay =
            DateTime.fromMillisecondsSinceEpoch(
              message.createdAt!,
              isUtc: dateIsUtc,
            ).day !=
            DateTime.fromMillisecondsSinceEpoch(
              nextMessage.createdAt!,
              isUtc: dateIsUtc,
            ).day;

        nextMessageInGroup =
            nextMessageSameAuthor &&
            message.id != lastReadMessageId &&
            nextMessage.createdAt! - message.createdAt! <=
                groupMessagesThreshold;
      }

      if (isFirst && messageHasCreatedAt) {
        chatMessages.insert(
          0,
          DateHeader(
            dateTime: DateTime.fromMillisecondsSinceEpoch(
              message.createdAt!,
              isUtc: dateIsUtc,
            ),
            text: customDateHeaderText != null
                ? customDateHeaderText(
                    DateTime.fromMillisecondsSinceEpoch(
                      message.createdAt!,
                      isUtc: dateIsUtc,
                    ),
                  )
                : formattedDateTimeRep(
                    DateTime.fromMillisecondsSinceEpoch(
                      message.createdAt!,
                      isUtc: dateIsUtc,
                    ),
                    dateFormat: dateFormat,
                    dateLocale: dateLocale,
                    timeFormat: timeFormat,
                  ),
          ),
        );
      }

      chatMessages.insert(0, {
        'message': message,
        'nextMessageInGroup': nextMessageInGroup,
        'showName': notMyMessage && showUserNames && showName,
        'showStatus': message.showStatus ?? true,
      });

      if (!nextMessageInGroup) {
        chatMessages.insert(0, MessageSpacer(height: 12, id: message.id));
      }

      if (nextMessageDifferentDay || nextMessageDateThreshold) {
        chatMessages.insert(
          0,
          DateHeader(
            dateTime: DateTime.fromMillisecondsSinceEpoch(
              nextMessage!.createdAt!,
              isUtc: dateIsUtc,
            ),
            text: customDateHeaderText != null
                ? customDateHeaderText(
                    DateTime.fromMillisecondsSinceEpoch(
                      nextMessage.createdAt!,
                      isUtc: dateIsUtc,
                    ),
                  )
                : formattedDateTimeRep(
                    DateTime.fromMillisecondsSinceEpoch(
                      nextMessage.createdAt!,
                      isUtc: dateIsUtc,
                    ),
                    dateFormat: dateFormat,
                    dateLocale: dateLocale,
                    timeFormat: timeFormat,
                  ),
          ),
        );
      }

      if (message.id == lastReadMessageId && !isLast) {
        chatMessages.insert(
          0,
          UnreadHeaderData(
            marginTop: nextMessageDifferentDay || nextMessageDateThreshold
                ? 0
                : 8,
          ),
        );
      }

      if (message is ImageMessageModel) {
        if (isWeb) {
          if (message.uri.startsWith('http') ||
              message.uri.startsWith('blob')) {
            gallery.add(PreviewImage(id: message.id, uri: message.uri));
          }
        } else {
          gallery.add(PreviewImage(id: message.id, uri: message.uri));
        }
      }
    }

    return [chatMessages, gallery];
  }

  /// Parses provided text and returns [PreviewData] for the first found link.
  /// Optionally accepts an [imageSizeResolver] to obtain image dimensions
  /// without depending on Flutter. If null, dimensions default to 0.0.
  ///
  /// [proxy] is prepended to the request URL and to image URLs, but never to
  /// [PreviewData.link], which always holds the original URL.
  ///
  /// Does not throw: when the request fails, times out or returns a non-2xx
  /// status, the data found so far (usually just the link) is returned and
  /// the error is passed to [onError]. Errors are also logged in debug builds.
  Future<PreviewData> getPreviewData(
    String text, {
    Future<({double height, double width})> Function(String url)?
    imageSizeResolver,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? proxy,
    Duration? requestTimeout,
    String? userAgent,
  }) async {
    const previewData = PreviewData();

    String? previewDataDescription;
    PreviewDataImage? previewDataImage;
    String? previewDataTitle;
    String? previewDataUrl;

    try {
      final emailRegexp = RegExp(
        ChatCoreRegex.regexEmail,
        caseSensitive: false,
      );
      final textWithoutEmails = text
          .replaceAllMapped(emailRegexp, (match) => '')
          .trim();
      if (textWithoutEmails.isEmpty) return previewData;

      final urlRegexp = RegExp(ChatCoreRegex.regexLink, caseSensitive: false);
      final matches = urlRegexp.allMatches(textWithoutEmails);
      if (matches.isEmpty) return previewData;

      var url = textWithoutEmails.substring(
        matches.first.start,
        matches.first.end,
      );

      if (!url.toLowerCase().startsWith('http')) {
        url = 'https://$url';
      }
      previewDataUrl = url;
      final requestUrl = _calculateUrl(url, proxy);

      // A single deadline covers both the headers and the body.
      final client = http.Client();
      final ({String contentType, List<int>? body}) page;
      try {
        page = await _fetchPage(
          client,
          Uri.parse(requestUrl),
          userAgent ?? 'WhatsApp/2',
        ).timeout(requestTimeout ?? const Duration(seconds: 5));
      } finally {
        client.close();
      }

      final imageRegexp = RegExp(
        ChatCoreRegex.regexImageContentType,
        caseSensitive: false,
      );

      if (imageRegexp.hasMatch(page.contentType)) {
        if (_isSkippedImageType(page.contentType)) {
          return PreviewData(link: previewDataUrl);
        }

        final size = imageSizeResolver != null
            ? await imageSizeResolver(requestUrl)
            : (height: 0.0, width: 0.0);
        previewDataImage = PreviewDataImage(
          height: size.height,
          url: requestUrl,
          width: size.width,
        );
        return PreviewData(image: previewDataImage, link: previewDataUrl);
      }

      final body = page.body;
      // Not an HTML page (PDF, video, ...): nothing to extract.
      if (body == null) return PreviewData(link: previewDataUrl);

      final document = _parseDocument(body, page.contentType);
      // Declared charset that dart:convert cannot decode.
      if (document == null) return PreviewData(link: previewDataUrl);

      final title = _getTitle(document);
      if (title != null) {
        previewDataTitle = title.trim();
      }

      final description = _getDescription(document);
      if (description != null) {
        previewDataDescription = description.trim();
      }

      final imageUrls = _getImageUrls(document, url);

      String imageUrl;

      if (imageUrls.isNotEmpty) {
        imageUrl = imageUrls.length == 1
            ? _calculateUrl(imageUrls[0], proxy)
            : await _getBiggestImageUrl(imageUrls, proxy, imageSizeResolver);

        final size = imageSizeResolver != null
            ? await imageSizeResolver(imageUrl)
            : (height: 0.0, width: 0.0);
        previewDataImage = PreviewDataImage(
          height: size.height,
          url: imageUrl,
          width: size.width,
        );
      }
      return PreviewData(
        description: previewDataDescription,
        image: previewDataImage,
        link: previewDataUrl,
        title: previewDataTitle,
      );
    } catch (error, stackTrace) {
      _reportPreviewError(error, stackTrace, onError);
      return PreviewData(
        description: previewDataDescription,
        image: previewDataImage,
        link: previewDataUrl,
        title: previewDataTitle,
      );
    }
  }

  String _calculateUrl(String baseUrl, String? proxy) {
    if (proxy != null) {
      return '$proxy$baseUrl';
    }

    return baseUrl;
  }

  String? _getMetaContent(Document document, String propertyValue) {
    final meta = document.getElementsByTagName('meta');
    final element = meta.firstWhere(
      (e) => e.attributes['property'] == propertyValue,
      orElse: () => meta.firstWhere(
        (e) => e.attributes['name'] == propertyValue,
        orElse: () => Element.tag(null),
      ),
    );

    return element.attributes['content']?.trim();
  }

  void _reportPreviewError(
    Object error,
    StackTrace stackTrace,
    void Function(Object error, StackTrace stackTrace)? onError,
  ) {
    // Debug builds only: error messages can contain the URL the user shared.
    assert(() {
      developer.log(
        'getPreviewData failed',
        name: 'chat_message_core',
        error: error,
        stackTrace: stackTrace,
      );
      return true;
    }());
    onError?.call(error, stackTrace);
  }

  /// Sends a GET to [uri] and reads the body only for HTML responses, so
  /// direct image and media links are never downloaded.
  Future<({String contentType, List<int>? body})> _fetchPage(
    http.Client client,
    Uri uri,
    String userAgent,
  ) async {
    final request = http.Request('GET', uri)..headers['User-Agent'] = userAgent;
    final response = await client.send(request);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      await response.stream.listen(null).cancel();
      throw http.ClientException('HTTP ${response.statusCode}', uri);
    }

    final contentType = (response.headers['content-type'] ?? '').toLowerCase();
    final isHtml =
        contentType.isEmpty ||
        contentType.contains('text/html') ||
        contentType.contains('application/xhtml+xml');

    if (!isHtml) {
      await response.stream.listen(null).cancel();
      return (contentType: contentType, body: null);
    }

    return (contentType: contentType, body: await response.stream.toBytes());
  }

  /// Matches the formats skipped for og:image and <img> in [_getActualImageUrl].
  bool _isSkippedImageType(String contentType) {
    final mimeType = contentType.split(';').first.trim();
    return mimeType == 'image/svg+xml' || mimeType == 'image/gif';
  }

  /// Decodes [body] with the charset from [contentType] or a <meta> tag,
  /// defaulting to UTF-8. Returns null for charsets dart:convert can't decode.
  Document? _parseDocument(List<int> body, String contentType) {
    final document = parser.parse(utf8.decode(body, allowMalformed: true));
    final charset =
        _charsetFromContentType(contentType) ?? _getMetaCharset(document);

    if (charset == null || charset == 'utf-8' || charset == 'utf8') {
      return document;
    }

    final encoding = Encoding.getByName(charset);
    if (encoding == null) return null;

    return parser.parse(encoding.decode(body));
  }

  String? _charsetFromContentType(String contentType) => RegExp(
    r'''charset=["']?([\w.:-]+)''',
    caseSensitive: false,
  ).firstMatch(contentType)?.group(1)?.toLowerCase();

  String? _getMetaCharset(Document document) {
    for (final meta in document.getElementsByTagName('meta')) {
      final charset = meta.attributes['charset'];
      if (charset != null) return charset.trim().toLowerCase();

      if (meta.attributes['http-equiv']?.toLowerCase() == 'content-type') {
        final fromContent = _charsetFromContentType(
          meta.attributes['content'] ?? '',
        );
        if (fromContent != null) return fromContent;
      }
    }
    return null;
  }

  String? _getTitle(Document document) {
    final titleElements = document.getElementsByTagName('title');
    if (titleElements.isNotEmpty) return titleElements.first.text;

    return _getMetaContent(document, 'og:title') ??
        _getMetaContent(document, 'twitter:title') ??
        _getMetaContent(document, 'og:site_name');
  }

  String? _getDescription(Document document) =>
      _getMetaContent(document, 'og:description') ??
      _getMetaContent(document, 'description') ??
      _getMetaContent(document, 'twitter:description');

  List<String> _getImageUrls(Document document, String baseUrl) {
    final meta = document.getElementsByTagName('meta');
    var attribute = 'content';
    var elements = meta
        .where(
          (e) =>
              e.attributes['property'] == 'og:image' ||
              e.attributes['property'] == 'twitter:image',
        )
        .toList();

    if (elements.isEmpty) {
      elements = document.getElementsByTagName('img');
      attribute = 'src';
    }

    return elements.fold<List<String>>([], (previousValue, element) {
      final actualImageUrl = _getActualImageUrl(
        baseUrl,
        element.attributes[attribute]?.trim(),
      );

      return actualImageUrl != null
          ? [...previousValue, actualImageUrl]
          : previousValue;
    });
  }

  String? _getActualImageUrl(String baseUrl, String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty || imageUrl.startsWith('data')) {
      return null;
    }

    if (imageUrl.contains('.svg') || imageUrl.contains('.gif')) return null;

    if (imageUrl.startsWith('//')) imageUrl = 'https:$imageUrl';

    if (!imageUrl.startsWith('http')) {
      if (baseUrl.endsWith('/') && imageUrl.startsWith('/')) {
        imageUrl = '${baseUrl.substring(0, baseUrl.length - 1)}$imageUrl';
      } else if (!baseUrl.endsWith('/') && !imageUrl.startsWith('/')) {
        imageUrl = '$baseUrl/$imageUrl';
      } else {
        imageUrl = '$baseUrl$imageUrl';
      }
    }

    return imageUrl;
  }

  Future<String> _getBiggestImageUrl(
    List<String> imageUrls,
    String? proxy,
    Future<({double height, double width})> Function(String url)?
    imageSizeResolver,
  ) async {
    if (imageUrls.length > 5) {
      imageUrls.removeRange(5, imageUrls.length);
    }

    var currentUrl = _calculateUrl(imageUrls[0], proxy);
    var currentArea = 0.0;

    await Future.forEach(imageUrls, (String url) async {
      final resolvedUrl = _calculateUrl(url, proxy);
      final size = imageSizeResolver != null
          ? await imageSizeResolver(resolvedUrl)
          : (height: 0.0, width: 0.0);
      final area = size.width * size.height;
      if (area > currentArea) {
        currentArea = area;
        currentUrl = resolvedUrl;
      }
    });

    return currentUrl;
  }
}

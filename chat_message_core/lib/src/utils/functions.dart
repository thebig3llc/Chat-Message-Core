import 'dart:math';
import 'package:intl/intl.dart';
import '../models/message.dart';
import '../models/image_message.dart';
import '../models/text_message.dart';
import '../models/chat_user.dart';
import '../enums/message_type.dart';
import '../models/date_header.dart';
import '../models/message_spacer.dart';
import '../models/preview_image.dart';
import '../models/unread_header_data.dart';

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
  final formattedDate =
      dateFormat != null
          ? dateFormat.format(dateTime)
          : DateFormat.MMMd(dateLocale).format(dateTime);
  final formattedTime =
      timeFormat != null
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
          nextMessage.createdAt! - message.createdAt! <= groupMessagesThreshold;
    }

    if (isFirst && messageHasCreatedAt) {
      chatMessages.insert(
        0,
        DateHeader(
          dateTime: DateTime.fromMillisecondsSinceEpoch(
            message.createdAt!,
            isUtc: dateIsUtc,
          ),
          text:
              customDateHeaderText != null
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
          text:
              customDateHeaderText != null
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
          marginTop:
              nextMessageDifferentDay || nextMessageDateThreshold ? 0 : 8,
        ),
      );
    }

    if (message is ImageMessageModel) {
      if (isWeb) {
        if (message.uri.startsWith('http') || message.uri.startsWith('blob')) {
          gallery.add(PreviewImage(id: message.id, uri: message.uri));
        }
      } else {
        gallery.add(PreviewImage(id: message.id, uri: message.uri));
      }
    }
  }

  return [chatMessages, gallery];
}

library chat_message_core;

// ── Enums ────────────────────────────────────────────────────────────────────
export 'src/enums/message_status.dart';
export 'src/enums/message_type.dart';
export 'src/enums/parsed_type.dart';

// ── Models ───────────────────────────────────────────────────────────────────
export 'src/models/message.dart';
export 'src/models/text_message.dart';
export 'src/models/image_message.dart';
export 'src/models/audio_message.dart';
export 'src/models/video_message.dart';
export 'src/models/partial_text.dart';
export 'src/models/partial_image.dart';
export 'src/models/partial_audio.dart';
export 'src/models/partial_video.dart';
export 'src/models/chat_user.dart';
export 'src/models/room.dart';
export 'src/models/preview_data.dart';
export 'src/models/date_header.dart';
export 'src/models/message_spacer.dart';
export 'src/models/unread_header_data.dart';
export 'src/models/preview_image.dart';

// ── Utils ────────────────────────────────────────────────────────────────────
export 'src/utils/chat_l10n.dart';
export 'src/utils/regex.dart' show regexEmail, regexImageContentType, regexLink;
export 'src/utils/functions.dart'
    show formatBytes, getUserInitials, getUserName, calculateChatMessages;
export 'src/utils/preview_data_fetcher.dart' show getPreviewData;

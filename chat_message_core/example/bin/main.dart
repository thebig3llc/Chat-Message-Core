import 'package:chat_message_core/chat_message_core.dart';

void main() async {
  print('=== chat_message_core Example ===\n');

  // ── Users ────────────────────────────────────────────────────────────────
  final alice = const ChatUser(
    id: 'user-alice',
    firstName: 'Alice',
    lastName: 'Smith',
    imageUrl: 'https://example.com/alice.jpg',
  );

  final bob = const ChatUser(
    id: 'user-bob',
    firstName: 'Bob',
    lastName: 'Jones',
  );

  print('--- Users ---');
  print('Name   : ${ChatCoreFunctions().getUserName(alice)}');
  print('Initials: ${ChatCoreFunctions().getUserInitials(alice)}');
  print('Name   : ${ChatCoreFunctions().getUserName(bob)}');
  print('Initials: ${ChatCoreFunctions().getUserInitials(bob)}');
  print(
    'Equal? : ${alice == alice.copyWith(imageUrl: 'https://example.com/alice.jpg')}',
  );
  print('');

  // ── Messages ─────────────────────────────────────────────────────────────
  final now = DateTime.now().millisecondsSinceEpoch;
  final fiveMinutesAgo = now - const Duration(minutes: 5).inMilliseconds;
  final tenMinutesAgo = now - const Duration(minutes: 10).inMilliseconds;
  final yesterday = now - const Duration(hours: 25).inMilliseconds;

  final textMsg1 = TextMessageModel(
    id: 'msg-1',
    author: alice,
    text: 'Hey Bob! How are you?',
    createdAt: yesterday,
    status: Status.seen,
  );

  final textMsg2 = TextMessageModel(
    id: 'msg-2',
    author: bob,
    text: "Hey Alice! I'm doing great, thanks!",
    createdAt: tenMinutesAgo,
    status: Status.seen,
  );

  final imageMsg = ImageMessageModel(
    id: 'msg-3',
    author: alice,
    name: 'photo.jpg',
    uri: 'https://example.com/photo.jpg',
    size: 2048576,
    width: 1920,
    height: 1080,
    createdAt: fiveMinutesAgo,
    status: Status.delivered,
  );

  final audioMsg = AudioMessageModel(
    id: 'msg-4',
    author: bob,
    name: 'voice-note.m4a',
    uri: 'https://example.com/voice-note.m4a',
    size: 512000,
    duration: const Duration(seconds: 12),
    mimeType: 'audio/m4a',
    createdAt: now,
    status: Status.sent,
  );

  print('--- Messages ---');
  print(
    'Text  : "${textMsg1.text}" by ${ChatCoreFunctions().getUserName(textMsg1.author)} [${textMsg1.status}]',
  );
  print(
    'Text  : "${textMsg2.text}" by ${ChatCoreFunctions().getUserName(textMsg2.author)} [${textMsg2.status}]',
  );
  print(
    'Image : ${imageMsg.name} (${ChatCoreFunctions().formatBytes(imageMsg.size.toInt())}) — ${imageMsg.width}x${imageMsg.height}',
  );
  print(
    'Audio : ${audioMsg.name} (${ChatCoreFunctions().formatBytes(audioMsg.size.toInt())}) — ${audioMsg.duration.inSeconds}s',
  );
  print('');

  // ── copyWith ─────────────────────────────────────────────────────────────
  final updatedText =
      textMsg2.copyWith(status: Status.seen) as TextMessageModel;
  print('--- copyWith ---');
  print('Status before: ${textMsg2.status}');
  print('Status after : ${updatedText.status}');
  print('');

  // ── JSON round-trip ──────────────────────────────────────────────────────
  print('--- JSON serialization ---');
  final json = textMsg1.toJson();
  print('toJson keys: ${json.keys.toList()}');
  final restored = MessageModel.fromJson(json) as TextMessageModel;
  print('fromJson text: "${restored.text}"');
  print('Round-trip equal: ${textMsg1 == restored}');
  print('');

  // ── Partial messages ─────────────────────────────────────────────────────
  print('--- Partial messages ---');
  final partial = const PartialTextModel(
    text: 'A partial message being composed…',
  );
  final full = TextMessageModel.fromPartial(
    id: 'msg-5',
    author: alice,
    partialText: partial,
    createdAt: now,
    status: Status.sending,
  );
  print('Partial text : "${partial.text}"');
  print('Full message : "${full.text}" [${full.status}]');
  print('');

  // ── Room ─────────────────────────────────────────────────────────────────
  final messages = <MessageModel>[textMsg1, textMsg2, imageMsg, audioMsg];
  final room = Room(
    id: 'room-001',
    users: [alice, bob],
    name: 'Alice & Bob',
    lastMessages: messages,
  );

  print('--- Room ---');
  print('Room  : ${room.name} (id: ${room.id})');
  print(
    'Users : ${room.users.map(ChatCoreFunctions().getUserName).join(', ')}',
  );
  print('Messages in room: ${room.lastMessages?.length}');
  print('');

  // ── calculateChatMessages ────────────────────────────────────────────────
  print('--- calculateChatMessages ---');
  final result = ChatCoreFunctions().calculateChatMessages(
    messages,
    alice,
    dateHeaderThreshold: const Duration(minutes: 15).inMilliseconds,
    groupMessagesThreshold: const Duration(minutes: 1).inMilliseconds,
    showUserNames: true,
  );

  final chatItems = result[0] as List<Object>;
  final gallery = result[1] as List<PreviewImage>;

  var dateHeaders = 0;
  var spacers = 0;
  var messageItems = 0;

  for (final item in chatItems) {
    if (item is DateHeader) {
      dateHeaders++;
    } else if (item is MessageSpacer) {
      spacers++;
    } else if (item is Map) {
      messageItems++;
    }
  }

  print('Total items   : ${chatItems.length}');
  print('Date headers  : $dateHeaders');
  print('Spacers       : $spacers');
  print('Message items : $messageItems');
  print('Gallery images: ${gallery.length}');
  print('');

  // ── formatBytes ───────────────────────────────────────────────────────────
  print('--- formatBytes ---');
  for (final bytes in [0, 512, 1024, 1536000, 10485760, 1073741824]) {
    print('  $bytes B → ${ChatCoreFunctions().formatBytes(bytes)}');
  }
  print('');

  // ── Link preview fetch (requires network) ────────────────────────────────
  print('--- getPreviewData (network call) ---');
  try {
    final preview = await ChatCoreFunctions().getPreviewData(
      'https://flutter.dev',
    );
    print('Title : ${preview.title}');
    print('Desc  : ${preview.description}');
    print('Link  : ${preview.link}');
  } catch (e) {
    print('Preview fetch skipped: $e');
  }

  print('\n=== Done ===');
}

import 'dart:convert';

import 'package:chat_message_core/chat_message_core.dart';

const alice = ChatUser(
  id: 'alice',
  firstName: 'Alice',
  lastName: 'Smith',
  imageUrl: 'https://example.com/alice.jpg',
  createdAt: 1000,
);

const bob = ChatUser(id: 'bob', firstName: 'Bob', lastName: 'Jones');

const preview = PreviewData(
  description: 'An example page',
  image: PreviewDataImage(
    height: 630,
    url: 'https://example.com/og.png',
    width: 1200,
  ),
  link: 'https://example.com',
  title: 'Example',
);

TextMessageModel textMessage({
  String id = 'text-1',
  ChatUser author = alice,
  int? createdAt = 1700000000000,
  MessageModel? repliedMessage,
}) => TextMessageModel(
  author: author,
  createdAt: createdAt,
  id: id,
  previewData: preview,
  remoteId: 'remote-$id',
  repliedMessage: repliedMessage,
  roomId: 'room-1',
  showStatus: true,
  status: Status.sent,
  text: 'Hello, world!',
  updatedAt: 1700000001000,
);

ImageMessageModel imageMessage({
  String id = 'image-1',
  ChatUser author = alice,
  int? createdAt = 1700000000000,
  String uri = 'https://example.com/photo.jpg',
}) => ImageMessageModel(
  author: author,
  createdAt: createdAt,
  height: 1080,
  id: id,
  name: 'photo.jpg',
  remoteId: 'remote-$id',
  roomId: 'room-1',
  showStatus: true,
  size: 2048576,
  status: Status.delivered,
  updatedAt: 1700000001000,
  uri: uri,
  width: 1920,
);

AudioMessageModel audioMessage({String id = 'audio-1'}) => AudioMessageModel(
  author: bob,
  createdAt: 1700000000000,
  duration: const Duration(seconds: 12),
  id: id,
  mimeType: 'audio/m4a',
  name: 'voice-note.m4a',
  remoteId: 'remote-$id',
  roomId: 'room-1',
  showStatus: true,
  size: 512000,
  status: Status.sent,
  updatedAt: 1700000001000,
  uri: 'https://example.com/voice-note.m4a',
);

VideoMessageModel videoMessage({String id = 'video-1'}) => VideoMessageModel(
  author: bob,
  createdAt: 1700000000000,
  height: 720,
  id: id,
  name: 'clip.mp4',
  remoteId: 'remote-$id',
  roomId: 'room-1',
  showStatus: true,
  size: 10485760,
  status: Status.seen,
  updatedAt: 1700000001000,
  uri: 'https://example.com/clip.mp4',
  width: 1280,
);

/// Simulates sending a value over the wire: encode to a JSON string and
/// decode it back into plain maps and lists.
Map<String, dynamic> throughJsonString(Object value) =>
    jsonDecode(jsonEncode(value)) as Map<String, dynamic>;

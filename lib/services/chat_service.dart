import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../models/chat_model.dart';
import '../models/message_model.dart';
import 'storage_service.dart';

class ChatService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final StorageService _storage = StorageService();

  /// ID chat 1v1 selalu sama untuk dua orang, siapa pun yang mulai.
  static String chatIdFor(String a, String b) {
    final ids = [a, b]..sort();
    return ids.join('_');
  }

  Stream<List<ChatModel>> chatsStream(String uid) {
    return _db
        .collection('chats')
        .where('participants', arrayContains: uid)
        .snapshots()
        .map((s) {
      final list = s.docs.map((d) => ChatModel.fromMap(d.data(), d.id)).toList();
      list.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
      return list;
    });
  }

  /// Terbaru di index 0 (dipakai ListView reverse).
  Stream<List<MessageModel>> messagesStream(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(300)
        .snapshots()
        .map((s) =>
            s.docs.map((d) => MessageModel.fromMap(d.data(), d.id)).toList());
  }

  Future<void> sendText({
    required String chatId,
    required String myUid,
    required String otherUid,
    required String text,
    ReplyInfo? replyTo,
  }) {
    return _send(
      chatId: chatId,
      myUid: myUid,
      otherUid: otherUid,
      build: (id) => MessageModel(
        id: id,
        senderId: myUid,
        type: MessageType.text,
        text: text,
        replyTo: replyTo,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> sendSticker({
    required String chatId,
    required String myUid,
    required String otherUid,
    required String emoji,
    ReplyInfo? replyTo,
  }) {
    return _send(
      chatId: chatId,
      myUid: myUid,
      otherUid: otherUid,
      build: (id) => MessageModel(
        id: id,
        senderId: myUid,
        type: MessageType.sticker,
        text: emoji,
        replyTo: replyTo,
        createdAt: DateTime.now(),
      ),
    );
  }

  /// Foto, video, dan voice note.
  Future<void> sendMedia({
    required String chatId,
    required String myUid,
    required String otherUid,
    required XFile file,
    required MessageType type,
    int? durationMs,
    String? ext,
    ReplyInfo? replyTo,
  }) async {
    final url = await _storage.uploadChatMedia(
      folder: 'chats/$chatId',
      file: file,
      type: type,
      ext: ext,
    );
    await _send(
      chatId: chatId,
      myUid: myUid,
      otherUid: otherUid,
      build: (id) => MessageModel(
        id: id,
        senderId: myUid,
        type: type,
        mediaUrl: url,
        durationMs: durationMs,
        replyTo: replyTo,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> _send({
    required String chatId,
    required String myUid,
    required String otherUid,
    required MessageModel Function(String id) build,
  }) async {
    final chatRef = _db.collection('chats').doc(chatId);
    final msgRef = chatRef.collection('messages').doc();
    final message = build(msgRef.id);

    final batch = _db.batch();
    batch.set(msgRef, message.toMap());
    batch.set(
      chatRef,
      {
        'participants': [myUid, otherUid],
        'lastMessage': message.preview,
        'lastMessageAt': message.createdAt.millisecondsSinceEpoch,
        'lastSenderId': myUid,
        'unread': {otherUid: FieldValue.increment(1)},
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  /// Tandai pesan masuk sebagai sudah dibaca.
  Future<void> markIncomingRead(String chatId, List<String> messageIds) async {
    if (messageIds.isEmpty) return;
    try {
      final batch = _db.batch();
      final col = _db.collection('chats').doc(chatId).collection('messages');
      for (final id in messageIds) {
        batch.update(col.doc(id), {'isRead': true});
      }
      await batch.commit();
    } catch (e) {
      debugPrint('markIncomingRead gagal: $e');
    }
  }

  /// Nolkan penghitung belum dibaca milik saya.
  Future<void> resetUnread(String chatId, String myUid) async {
    try {
      await _db.collection('chats').doc(chatId).update({'unread.$myUid': 0});
    } catch (_) {
      // dokumen chat belum ada (belum pernah ada pesan) - abaikan
    }
  }
}

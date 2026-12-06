import 'dart:io';
import 'dart:math';

import 'package:firebase_storage/firebase_storage.dart';

import '../models/message_model.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<String> uploadFile({
    required File file,
    required String path,
    String? contentType,
  }) async {
    final ref = _storage.ref().child(path);
    await ref.putFile(
      file,
      contentType == null ? null : SettableMetadata(contentType: contentType),
    );
    return ref.getDownloadURL();
  }

  String _uniqueName(String ext) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rand = Random().nextInt(99999);
    return '${ts}_$rand.$ext';
  }

  String _extOf(File file, String fallback) {
    final p = file.path;
    final dot = p.lastIndexOf('.');
    if (dot == -1 || dot == p.length - 1) return fallback;
    final ext = p.substring(dot + 1).toLowerCase();
    // jaga-jaga supaya tidak ada karakter aneh di path
    if (!RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext)) return fallback;
    return ext;
  }

  String _contentType(MessageType type, String ext) {
    switch (type) {
      case MessageType.image:
        return ext == 'png' ? 'image/png' : 'image/jpeg';
      case MessageType.video:
        return ext == 'mov' ? 'video/quicktime' : 'video/mp4';
      case MessageType.audio:
        return 'audio/mp4';
      case MessageType.text:
      case MessageType.sticker:
        return 'application/octet-stream';
    }
  }

  Future<String> uploadProfilePhoto(String uid, File file) {
    final ext = _extOf(file, 'jpg');
    return uploadFile(
      file: file,
      path: 'profiles/$uid/${_uniqueName(ext)}',
      contentType: _contentType(MessageType.image, ext),
    );
  }

  Future<String> uploadGroupPhoto(String groupId, File file) {
    final ext = _extOf(file, 'jpg');
    return uploadFile(
      file: file,
      path: 'groups/$groupId/${_uniqueName(ext)}',
      contentType: _contentType(MessageType.image, ext),
    );
  }

  Future<String> uploadStatusImage(String uid, File file) {
    final ext = _extOf(file, 'jpg');
    return uploadFile(
      file: file,
      path: 'statuses/$uid/${_uniqueName(ext)}',
      contentType: _contentType(MessageType.image, ext),
    );
  }

  /// [folder] contoh: chats/{chatId} atau groups/{groupId}/media
  Future<String> uploadChatMedia({
    required String folder,
    required File file,
    required MessageType type,
  }) {
    final fallback = type == MessageType.video
        ? 'mp4'
        : (type == MessageType.audio ? 'm4a' : 'jpg');
    final ext = _extOf(file, fallback);
    return uploadFile(
      file: file,
      path: '$folder/${_uniqueName(ext)}',
      contentType: _contentType(type, ext),
    );
  }
}

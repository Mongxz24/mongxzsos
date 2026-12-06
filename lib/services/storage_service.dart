import 'dart:io';
import 'dart:math';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../models/message_model.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Unggah file. Di web memakai bytes, di HP memakai file langsung.
  Future<String> uploadFile({
    required XFile file,
    required String path,
    String? contentType,
  }) async {
    final ref = _storage.ref().child(path);
    final metadata =
        contentType == null ? null : SettableMetadata(contentType: contentType);
    if (kIsWeb) {
      final bytes = await file.readAsBytes();
      await ref.putData(bytes, metadata);
    } else {
      await ref.putFile(File(file.path), metadata);
    }
    return ref.getDownloadURL();
  }

  String _uniqueName(String ext) {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final rand = Random().nextInt(99999);
    return '${ts}_$rand.$ext';
  }

  String _extOf(String name, String fallback) {
    final dot = name.lastIndexOf('.');
    if (dot == -1 || dot == name.length - 1) return fallback;
    final ext = name.substring(dot + 1).toLowerCase();
    // jaga-jaga supaya tidak ada karakter aneh di path
    if (!RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext)) return fallback;
    return ext;
  }

  String _contentType(MessageType type, String ext) {
    switch (type) {
      case MessageType.image:
        if (ext == 'png') return 'image/png';
        if (ext == 'webp') return 'image/webp';
        return 'image/jpeg';
      case MessageType.video:
        if (ext == 'mov') return 'video/quicktime';
        if (ext == 'webm') return 'video/webm';
        return 'video/mp4';
      case MessageType.audio:
        if (ext == 'webm') return 'audio/webm';
        if (ext == 'wav') return 'audio/wav';
        if (ext == 'ogg') return 'audio/ogg';
        return 'audio/mp4';
      case MessageType.text:
      case MessageType.sticker:
        return 'application/octet-stream';
    }
  }

  Future<String> uploadProfilePhoto(String uid, XFile file) {
    final ext = _extOf(file.name, 'jpg');
    return uploadFile(
      file: file,
      path: 'profiles/$uid/${_uniqueName(ext)}',
      contentType: _contentType(MessageType.image, ext),
    );
  }

  Future<String> uploadGroupPhoto(String groupId, XFile file) {
    final ext = _extOf(file.name, 'jpg');
    return uploadFile(
      file: file,
      path: 'groups/$groupId/${_uniqueName(ext)}',
      contentType: _contentType(MessageType.image, ext),
    );
  }

  Future<String> uploadStatusImage(String uid, XFile file) {
    final ext = _extOf(file.name, 'jpg');
    return uploadFile(
      file: file,
      path: 'statuses/$uid/${_uniqueName(ext)}',
      contentType: _contentType(MessageType.image, ext),
    );
  }

  /// [folder] contoh: chats/{chatId} atau groups/{groupId}/media.
  /// [ext] wajib diisi untuk rekaman suara di web (nama file blob tidak punya ekstensi).
  Future<String> uploadChatMedia({
    required String folder,
    required XFile file,
    required MessageType type,
    String? ext,
  }) {
    final fallback = type == MessageType.video
        ? 'mp4'
        : (type == MessageType.audio ? 'm4a' : 'jpg');
    final e = ext ?? _extOf(file.name, fallback);
    return uploadFile(
      file: file,
      path: '$folder/${_uniqueName(e)}',
      contentType: _contentType(type, e),
    );
  }
}

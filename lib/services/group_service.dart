import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../models/group_model.dart';
import '../models/message_model.dart';
import '../models/user_model.dart';
import 'storage_service.dart';

class GroupService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final StorageService _storage = StorageService();

  CollectionReference<Map<String, dynamic>> get _groups =>
      _db.collection('groups');

  // ------------------------------------------------------------- QUERY

  Stream<List<GroupModel>> groupsStream(String uid) {
    return _groups.where('members', arrayContains: uid).snapshots().map((s) {
      final list = s.docs.map((d) => GroupModel.fromMap(d.data(), d.id)).toList();
      list.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
      return list;
    });
  }

  Stream<GroupModel?> groupStream(String groupId) {
    return _groups.doc(groupId).snapshots().map((s) {
      final data = s.data();
      if (!s.exists || data == null) return null;
      return GroupModel.fromMap(data, s.id);
    });
  }

  Stream<List<MessageModel>> messagesStream(String groupId) {
    return _groups
        .doc(groupId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(300)
        .snapshots()
        .map((s) =>
            s.docs.map((d) => MessageModel.fromMap(d.data(), d.id)).toList());
  }

  // ------------------------------------------------------------ BUAT GRUP

  /// Pembuat otomatis jadi anggota + admin pertama.
  Future<String> createGroup({
    required UserModel creator,
    required String name,
    required List<String> memberUids,
    XFile? photo,
  }) async {
    final ref = _groups.doc();
    String? photoUrl;
    if (photo != null) {
      photoUrl = await _storage.uploadGroupPhoto(ref.id, photo);
    }
    final now = DateTime.now();
    final members = <String>{creator.uid, ...memberUids}.toList();
    final group = GroupModel(
      id: ref.id,
      name: name.trim(),
      photoUrl: photoUrl,
      createdBy: creator.uid,
      admins: [creator.uid],
      members: members,
      lastMessage: 'Grup dibuat',
      lastMessageAt: now,
      createdAt: now,
    );
    await ref.set(group.toMap());
    return ref.id;
  }

  // --------------------------------------------------------- KELOLA GRUP

  Future<void> renameGroup(String groupId, String name) {
    return _groups.doc(groupId).update({'name': name.trim()});
  }

  Future<void> changePhoto(String groupId, XFile photo) async {
    final url = await _storage.uploadGroupPhoto(groupId, photo);
    await _groups.doc(groupId).update({'photoUrl': url});
  }

  Future<void> addMembers(String groupId, List<String> uids) {
    if (uids.isEmpty) return Future.value();
    return _groups.doc(groupId).update({'members': FieldValue.arrayUnion(uids)});
  }

  /// Keluarkan anggota (sekaligus cabut admin-nya kalau ada).
  Future<void> removeMember(String groupId, String uid) {
    return _groups.doc(groupId).update({
      'members': FieldValue.arrayRemove([uid]),
      'admins': FieldValue.arrayRemove([uid]),
    });
  }

  /// Hanya PEMBUAT grup yang boleh memanggil ini (dijaga juga oleh Firestore rules).
  Future<void> setAdmin(String groupId, String uid, bool makeAdmin) {
    return _groups.doc(groupId).update({
      'admins': makeAdmin
          ? FieldValue.arrayUnion([uid])
          : FieldValue.arrayRemove([uid]),
    });
  }

  // --------------------------------------------------------------- PESAN

  Future<void> sendText({
    required String groupId,
    required UserModel me,
    required String text,
    ReplyInfo? replyTo,
  }) {
    return _send(
      groupId: groupId,
      build: (id) => MessageModel(
        id: id,
        senderId: me.uid,
        senderName: me.name,
        type: MessageType.text,
        text: text,
        replyTo: replyTo,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> sendSticker({
    required String groupId,
    required UserModel me,
    required String emoji,
    ReplyInfo? replyTo,
  }) {
    return _send(
      groupId: groupId,
      build: (id) => MessageModel(
        id: id,
        senderId: me.uid,
        senderName: me.name,
        type: MessageType.sticker,
        text: emoji,
        replyTo: replyTo,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> sendMedia({
    required String groupId,
    required UserModel me,
    required XFile file,
    required MessageType type,
    int? durationMs,
    String? ext,
    ReplyInfo? replyTo,
  }) async {
    final url = await _storage.uploadChatMedia(
      folder: 'groups/$groupId/media',
      file: file,
      type: type,
      ext: ext,
    );
    await _send(
      groupId: groupId,
      build: (id) => MessageModel(
        id: id,
        senderId: me.uid,
        senderName: me.name,
        type: type,
        mediaUrl: url,
        durationMs: durationMs,
        replyTo: replyTo,
        createdAt: DateTime.now(),
      ),
    );
  }

  Future<void> _send({
    required String groupId,
    required MessageModel Function(String id) build,
  }) async {
    final groupRef = _groups.doc(groupId);
    final msgRef = groupRef.collection('messages').doc();
    final message = build(msgRef.id);

    final batch = _db.batch();
    batch.set(msgRef, message.toMap());
    batch.update(groupRef, {
      'lastMessage': '${message.senderName}: ${message.preview}',
      'lastMessageAt': message.createdAt.millisecondsSinceEpoch,
    });
    await batch.commit();
  }
}

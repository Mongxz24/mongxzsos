import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../models/status_model.dart';
import '../models/user_model.dart';
import 'storage_service.dart';

class StatusService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final StorageService _storage = StorageService();

  CollectionReference<Map<String, dynamic>> get _statuses =>
      _db.collection('statuses');

  /// Semua status yang belum kedaluwarsa (24 jam). Filter kontak dilakukan di UI.
  Stream<List<StatusModel>> activeStatuses() {
    final now = DateTime.now().millisecondsSinceEpoch;
    return _statuses
        .where('expiresAt', isGreaterThan: now)
        .orderBy('expiresAt')
        .snapshots()
        .map((s) =>
            s.docs.map((d) => StatusModel.fromMap(d.data(), d.id)).toList());
  }

  Future<void> postText({
    required UserModel user,
    required String text,
    required int bgColor,
  }) {
    final now = DateTime.now();
    final status = StatusModel(
      id: '',
      userId: user.uid,
      userName: user.name,
      userPhoto: user.photoUrl,
      text: text.trim(),
      bgColor: bgColor,
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
    );
    return _statuses.add(status.toMap());
  }

  Future<void> postImage({
    required UserModel user,
    required XFile image,
    String? caption,
  }) async {
    final url = await _storage.uploadStatusImage(user.uid, image);
    final now = DateTime.now();
    final status = StatusModel(
      id: '',
      userId: user.uid,
      userName: user.name,
      userPhoto: user.photoUrl,
      imageUrl: url,
      text: (caption == null || caption.trim().isEmpty) ? null : caption.trim(),
      createdAt: now,
      expiresAt: now.add(const Duration(hours: 24)),
    );
    await _statuses.add(status.toMap());
  }

  Future<void> markViewed(String statusId, String uid) {
    return _statuses.doc(statusId).update({
      'viewers': FieldValue.arrayUnion([uid]),
    });
  }

  Future<void> setLike(String statusId, String uid, bool liked) {
    return _statuses.doc(statusId).update({
      'likes': liked
          ? FieldValue.arrayUnion([uid])
          : FieldValue.arrayRemove([uid]),
    });
  }

  Future<void> delete(String statusId) {
    return _statuses.doc(statusId).delete();
  }
}

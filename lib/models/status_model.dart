class StatusModel {
  final String id;
  final String userId;
  final String userName;
  final String? userPhoto;
  final String? imageUrl; // null = status teks
  final String? text; // isi status teks, atau keterangan foto
  final int bgColor; // warna latar status teks (ARGB int)
  final DateTime createdAt;
  final DateTime expiresAt; // 24 jam
  final List<String> viewers;
  final List<String> likes;

  const StatusModel({
    required this.id,
    required this.userId,
    required this.userName,
    this.userPhoto,
    this.imageUrl,
    this.text,
    this.bgColor = 0xFF2196F3,
    required this.createdAt,
    required this.expiresAt,
    this.viewers = const [],
    this.likes = const [],
  });

  factory StatusModel.fromMap(Map<String, dynamic> map, String id) {
    final photo = map['userPhoto'];
    return StatusModel(
      id: id,
      userId: (map['userId'] ?? '') as String,
      userName: (map['userName'] ?? '') as String,
      userPhoto: (photo is String && photo.isNotEmpty) ? photo : null,
      imageUrl: map['imageUrl'] as String?,
      text: map['text'] as String?,
      bgColor: ((map['bgColor'] ?? 0xFF2196F3) as num).toInt(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          ((map['createdAt'] ?? 0) as num).toInt()),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(
          ((map['expiresAt'] ?? 0) as num).toInt()),
      viewers: List<String>.from(map['viewers'] ?? const []),
      likes: List<String>.from(map['likes'] ?? const []),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userName': userName,
      'userPhoto': userPhoto,
      'imageUrl': imageUrl,
      'text': text,
      'bgColor': bgColor,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'expiresAt': expiresAt.millisecondsSinceEpoch,
      'viewers': viewers,
      'likes': likes,
    };
  }

  bool get isExpired => DateTime.now().isAfter(expiresAt);
  bool get isImage => imageUrl != null && imageUrl!.isNotEmpty;
  bool isLikedBy(String uid) => likes.contains(uid);
  bool isViewedBy(String uid) => viewers.contains(uid);
}

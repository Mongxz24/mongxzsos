class GroupModel {
  final String id;
  final String name;
  final String? photoUrl;
  final String createdBy; // pembuat grup (pemilik)
  final List<String> admins; // pembuat otomatis jadi admin
  final List<String> members;
  final String lastMessage;
  final DateTime lastMessageAt;
  final DateTime createdAt;

  const GroupModel({
    required this.id,
    required this.name,
    this.photoUrl,
    required this.createdBy,
    required this.admins,
    required this.members,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.createdAt,
  });

  factory GroupModel.fromMap(Map<String, dynamic> map, String id) {
    final photo = map['photoUrl'];
    return GroupModel(
      id: id,
      name: (map['name'] ?? '') as String,
      photoUrl: (photo is String && photo.isNotEmpty) ? photo : null,
      createdBy: (map['createdBy'] ?? '') as String,
      admins: List<String>.from(map['admins'] ?? const []),
      members: List<String>.from(map['members'] ?? const []),
      lastMessage: (map['lastMessage'] ?? '') as String,
      lastMessageAt: DateTime.fromMillisecondsSinceEpoch(
          ((map['lastMessageAt'] ?? 0) as num).toInt()),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          ((map['createdAt'] ?? 0) as num).toInt()),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'photoUrl': photoUrl,
      'createdBy': createdBy,
      'admins': admins,
      'members': members,
      'lastMessage': lastMessage,
      'lastMessageAt': lastMessageAt.millisecondsSinceEpoch,
      'createdAt': createdAt.millisecondsSinceEpoch,
    };
  }

  bool isCreator(String uid) => uid == createdBy;
  bool isAdmin(String uid) => admins.contains(uid) || uid == createdBy;
  bool isMember(String uid) => members.contains(uid);
}

class ChatModel {
  final String id;
  final List<String> participants; // [uid1, uid2]
  final String lastMessage;
  final DateTime lastMessageAt;
  final String? lastSenderId;
  final Map<String, int> unread; // uid -> jumlah pesan belum dibaca

  const ChatModel({
    required this.id,
    required this.participants,
    required this.lastMessage,
    required this.lastMessageAt,
    this.lastSenderId,
    this.unread = const {},
  });

  factory ChatModel.fromMap(Map<String, dynamic> map, String id) {
    final rawUnread = map['unread'];
    final unread = <String, int>{};
    if (rawUnread is Map) {
      rawUnread.forEach((k, v) {
        unread[k.toString()] = v is num ? v.toInt() : 0;
      });
    }
    return ChatModel(
      id: id,
      participants: List<String>.from(map['participants'] ?? const []),
      lastMessage: (map['lastMessage'] ?? '') as String,
      lastMessageAt: DateTime.fromMillisecondsSinceEpoch(
          ((map['lastMessageAt'] ?? 0) as num).toInt()),
      lastSenderId: map['lastSenderId'] as String?,
      unread: unread,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'participants': participants,
      'lastMessage': lastMessage,
      'lastMessageAt': lastMessageAt.millisecondsSinceEpoch,
      'lastSenderId': lastSenderId,
      'unread': unread,
    };
  }

  int unreadFor(String uid) => unread[uid] ?? 0;

  String otherUid(String myUid) {
    return participants.firstWhere((p) => p != myUid, orElse: () => '');
  }
}

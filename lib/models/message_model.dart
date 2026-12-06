enum MessageType { text, image, video, audio, sticker }

MessageType messageTypeFromString(String? s) {
  return MessageType.values.firstWhere(
    (e) => e.name == s,
    orElse: () => MessageType.text,
  );
}

/// Info pesan yang dibalas (reply)
class ReplyInfo {
  final String messageId;
  final String senderId;
  final String senderName;
  final String text; // ringkasan isi pesan yang dibalas
  final MessageType type;

  const ReplyInfo({
    required this.messageId,
    required this.senderId,
    required this.senderName,
    required this.text,
    this.type = MessageType.text,
  });

  factory ReplyInfo.fromMap(Map<String, dynamic> map) {
    return ReplyInfo(
      messageId: (map['messageId'] ?? '') as String,
      senderId: (map['senderId'] ?? '') as String,
      senderName: (map['senderName'] ?? '') as String,
      text: (map['text'] ?? '') as String,
      type: messageTypeFromString(map['type'] as String?),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'messageId': messageId,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'type': type.name,
    };
  }
}

class MessageModel {
  final String id;
  final String senderId;
  final String senderName; // dipakai di grup
  final MessageType type;
  final String text; // teks, atau emoji untuk stiker
  final String? mediaUrl;
  final int? durationMs; // untuk voice note
  final ReplyInfo? replyTo;
  final DateTime createdAt;
  final bool isRead;

  const MessageModel({
    required this.id,
    required this.senderId,
    this.senderName = '',
    this.type = MessageType.text,
    this.text = '',
    this.mediaUrl,
    this.durationMs,
    this.replyTo,
    required this.createdAt,
    this.isRead = false,
  });

  factory MessageModel.fromMap(Map<String, dynamic> map, String id) {
    final reply = map['replyTo'];
    final duration = map['durationMs'];
    return MessageModel(
      id: id,
      senderId: (map['senderId'] ?? '') as String,
      senderName: (map['senderName'] ?? '') as String,
      type: messageTypeFromString(map['type'] as String?),
      text: (map['text'] ?? '') as String,
      mediaUrl: map['mediaUrl'] as String?,
      durationMs: duration is num ? duration.toInt() : null,
      replyTo: reply is Map
          ? ReplyInfo.fromMap(Map<String, dynamic>.from(reply))
          : null,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          ((map['createdAt'] ?? 0) as num).toInt()),
      isRead: map['isRead'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'senderName': senderName,
      'type': type.name,
      'text': text,
      'mediaUrl': mediaUrl,
      'durationMs': durationMs,
      'replyTo': replyTo?.toMap(),
      'createdAt': createdAt.millisecondsSinceEpoch,
      'isRead': isRead,
    };
  }

  /// Ringkasan untuk daftar chat & kutipan balasan
  String get preview {
    switch (type) {
      case MessageType.text:
        return text;
      case MessageType.image:
        return '📷 Foto';
      case MessageType.video:
        return '🎥 Video';
      case MessageType.audio:
        return '🎤 Pesan suara';
      case MessageType.sticker:
        return 'Stiker $text';
    }
  }
}

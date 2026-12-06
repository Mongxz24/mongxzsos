class UserModel {
  final String uid;
  final String name;
  final String email;
  final String? photoUrl;
  final String bio;
  final String? phone; // format internasional tanpa '+', mis. 628123456789
  final bool profileComplete;
  final bool isOnline;
  final DateTime? lastSeen;

  const UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.photoUrl,
    this.bio = '',
    this.phone,
    this.profileComplete = false,
    this.isOnline = false,
    this.lastSeen,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    final photo = map['photoUrl'];
    final phone = map['phone'];
    final lastSeen = map['lastSeen'];
    return UserModel(
      uid: uid,
      name: (map['name'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      photoUrl: (photo is String && photo.isNotEmpty) ? photo : null,
      bio: (map['bio'] ?? '') as String,
      phone: (phone is String && phone.isNotEmpty) ? phone : null,
      profileComplete: map['profileComplete'] == true,
      isOnline: map['isOnline'] == true,
      lastSeen: lastSeen is num
          ? DateTime.fromMillisecondsSinceEpoch(lastSeen.toInt())
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'bio': bio,
      'phone': phone,
      'profileComplete': profileComplete,
      'isOnline': isOnline,
      'lastSeen': lastSeen?.millisecondsSinceEpoch,
    };
  }

  UserModel copyWith({
    String? name,
    String? photoUrl,
    String? bio,
    String? phone,
    bool? profileComplete,
    bool? isOnline,
    DateTime? lastSeen,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email,
      photoUrl: photoUrl ?? this.photoUrl,
      bio: bio ?? this.bio,
      phone: phone ?? this.phone,
      profileComplete: profileComplete ?? this.profileComplete,
      isOnline: isOnline ?? this.isOnline,
      lastSeen: lastSeen ?? this.lastSeen,
    );
  }
}

/// Satu catatan riwayat login (users/{uid}/logins/{id})
class LoginRecord {
  final String id;
  final String device;
  final String platform;
  final String method;
  final DateTime loginAt;

  const LoginRecord({
    required this.id,
    required this.device,
    required this.platform,
    required this.method,
    required this.loginAt,
  });

  factory LoginRecord.fromMap(Map<String, dynamic> map, String id) {
    return LoginRecord(
      id: id,
      device: (map['device'] ?? 'Perangkat tidak dikenal') as String,
      platform: (map['platform'] ?? '') as String,
      method: (map['method'] ?? 'google') as String,
      loginAt: DateTime.fromMillisecondsSinceEpoch(
          ((map['loginAt'] ?? 0) as num).toInt()),
    );
  }
}

import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/user_model.dart';

/// Dilempar kalau nomor sudah dipakai akun lain.
class PhoneAlreadyUsedException implements Exception {
  const PhoneAlreadyUsedException();
  @override
  String toString() => 'Nomor ini sudah dipakai akun lain.';
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  late final GoogleSignIn _googleSignIn = GoogleSignIn();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static const String defaultBio = 'Hai, saya pakai Mongxzsos';

  // ---------------------------------------------------------------- LOGIN

  /// Login dengan Google. Return null kalau user membatalkan.
  Future<User?> signInWithGoogle() async {
    User? user;

    if (kIsWeb) {
      // Web: jendela popup Google lewat Firebase Auth
      try {
        final cred = await _auth.signInWithPopup(GoogleAuthProvider());
        user = cred.user;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'popup-closed-by-user' ||
            e.code == 'cancelled-popup-request') {
          return null;
        }
        rethrow;
      }
    } else {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final UserCredential userCredential =
          await _auth.signInWithCredential(credential);
      user = userCredential.user;
    }
    if (user == null) return null;

    try {
      await _saveUserToFirestore(user);
      await _recordLogin(user.uid);
    } catch (e) {
      debugPrint('Gagal menyimpan data user: $e');
      await signOut();
      rethrow;
    }
    return user;
  }

  /// Buat dokumen user kalau belum ada (login pertama kali).
  Future<void> _saveUserToFirestore(User user) async {
    final userDoc = _firestore.collection('users').doc(user.uid);
    final docSnapshot = await userDoc.get();

    if (!docSnapshot.exists) {
      final now = DateTime.now().millisecondsSinceEpoch;
      await userDoc.set({
        'name': user.displayName ?? '',
        'email': user.email ?? '',
        'photoUrl': user.photoURL,
        'bio': defaultBio,
        'phone': null,
        'profileComplete': false, // sampai nama & nomor diisi
        'isOnline': true,
        'lastSeen': now,
        'createdAt': now,
      });
    }
  }

  // ------------------------------------------------------- RIWAYAT LOGIN

  Future<Map<String, String>> _deviceInfo() async {
    final plugin = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final i = await plugin.webBrowserInfo;
        return {
          'device': 'Browser ${i.browserName.name}',
          'platform': i.platform ?? 'Web',
        };
      }
      if (Platform.isAndroid) {
        final i = await plugin.androidInfo;
        return {
          'device': '${i.brand} ${i.model}',
          'platform': 'Android ${i.version.release}',
        };
      }
      if (Platform.isIOS) {
        final i = await plugin.iosInfo;
        return {
          'device': i.name,
          'platform': 'iOS ${i.systemVersion}',
        };
      }
    } catch (e) {
      debugPrint('Gagal baca info perangkat: $e');
    }
    return {
      'device': 'Perangkat tidak dikenal',
      'platform': kIsWeb ? 'Web' : Platform.operatingSystem,
    };
  }

  Future<void> _recordLogin(String uid) async {
    final info = await _deviceInfo();
    await _firestore.collection('users').doc(uid).collection('logins').add({
      'device': info['device'],
      'platform': info['platform'],
      'method': 'google',
      'loginAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Stream<List<LoginRecord>> loginHistoryStream(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('logins')
        .orderBy('loginAt', descending: true)
        .limit(50)
        .snapshots()
        .map((s) =>
            s.docs.map((d) => LoginRecord.fromMap(d.data(), d.id)).toList());
  }

  // ------------------------------------------------------------- PROFIL

  /// Normalisasi nomor ke format internasional tanpa '+'.
  /// 08123456789 -> 628123456789, +628123456789 -> 628123456789.
  /// Return null kalau tidak valid.
  static String? normalizePhone(String input) {
    final trimmed = input.trim();
    var digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;

    if (trimmed.startsWith('+')) {
      // sudah lengkap dengan kode negara
    } else if (digits.startsWith('00')) {
      digits = digits.substring(2);
    } else if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    } else if (digits.startsWith('8')) {
      digits = '62$digits';
    }
    // selain itu: dianggap sudah memakai kode negara (mis. 62812...)

    if (digits.length < 9 || digits.length > 15) return null;
    return digits;
  }

  /// Simpan nama + nomor WA setelah login Google (satu nomor = satu akun).
  Future<void> completeProfile({
    required String uid,
    required String name,
    required String phone, // sudah dinormalisasi
  }) async {
    final cleanName = name.trim();
    if (cleanName.length < 2) {
      throw const FormatException('Nama minimal 2 karakter');
    }
    final userRef = _firestore.collection('users').doc(uid);
    final phoneRef = _firestore.collection('phones').doc(phone);

    await _firestore.runTransaction((tx) async {
      final phoneSnap = await tx.get(phoneRef);
      if (phoneSnap.exists && phoneSnap.data()?['uid'] != uid) {
        throw const PhoneAlreadyUsedException();
      }
      if (!phoneSnap.exists) {
        tx.set(phoneRef, {
          'uid': uid,
          'createdAt': DateTime.now().millisecondsSinceEpoch,
        });
      }
      tx.set(
        userRef,
        {
          'name': cleanName,
          'phone': phone,
          'profileComplete': true,
        },
        SetOptions(merge: true),
      );
    });
  }

  Future<void> updateProfile({
    required String uid,
    String? name,
    String? bio,
    String? photoUrl,
  }) async {
    final data = <String, dynamic>{};
    if (name != null) data['name'] = name.trim();
    if (bio != null) data['bio'] = bio.trim();
    if (photoUrl != null) data['photoUrl'] = photoUrl;
    if (data.isEmpty) return;
    await _firestore.collection('users').doc(uid).update(data);
  }

  Future<void> setOnline(String uid, bool online) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'isOnline': online,
        'lastSeen': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (e) {
      debugPrint('Gagal update status online: $e');
    }
  }

  // ------------------------------------------------------------ QUERY USER

  Stream<UserModel?> userStream(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((s) {
      final data = s.data();
      if (!s.exists || data == null) return null;
      return UserModel.fromMap(data, s.id);
    });
  }

  Future<UserModel?> getUser(String uid) async {
    final s = await _firestore.collection('users').doc(uid).get();
    final data = s.data();
    if (!s.exists || data == null) return null;
    return UserModel.fromMap(data, s.id);
  }

  Future<List<UserModel>> getUsers(Iterable<String> uids) async {
    final results = await Future.wait(uids.map(getUser));
    return results.whereType<UserModel>().toList();
  }

  /// Cari user lewat nomor WA. Return null kalau belum terdaftar.
  /// Melempar FormatException kalau format nomor salah.
  Future<UserModel?> findUserByPhone(String raw) async {
    final phone = normalizePhone(raw);
    if (phone == null) {
      throw const FormatException(
          'Nomor tidak valid. Contoh: 08123456789 atau +628123456789');
    }
    final p = await _firestore.collection('phones').doc(phone).get();
    if (!p.exists) return null;
    final uid = p.data()?['uid'];
    if (uid is! String) return null;
    return getUser(uid);
  }

  // --------------------------------------------------------------- LOGOUT

  Future<void> signOut() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await setOnline(uid, false);
    }
    if (!kIsWeb) {
      try {
        await _googleSignIn.signOut();
      } catch (e) {
        debugPrint('Google signOut error: $e');
      }
    }
    await _auth.signOut();
  }

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
}

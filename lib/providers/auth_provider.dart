import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';

enum AuthStatus {
  loading, // sedang cek login / menunggu data user
  unauthenticated, // belum login -> LoginScreen
  needsProfile, // sudah login Google, nama & nomor belum diisi
  ready, // siap masuk Home
}

class AuthProvider extends ChangeNotifier {
  final AuthService service = AuthService();

  AuthStatus status = AuthStatus.loading;
  User? firebaseUser;
  UserModel? profile;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<UserModel?>? _userSub;

  AuthProvider() {
    _authSub = service.authStateChanges.listen(_onAuthChanged);
  }

  void _onAuthChanged(User? user) {
    _userSub?.cancel();
    _userSub = null;
    firebaseUser = user;
    profile = null;

    if (user == null) {
      status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    status = AuthStatus.loading;
    notifyListeners();

    _userSub = service.userStream(user.uid).listen(
      (p) {
        profile = p;
        if (p == null) {
          // dokumen user belum dibuat (sesaat setelah login pertama)
          status = AuthStatus.loading;
        } else {
          status =
              p.profileComplete ? AuthStatus.ready : AuthStatus.needsProfile;
        }
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Gagal membaca profil: $e');
        service.signOut();
      },
    );
  }

  Future<bool> signInWithGoogle() async {
    final user = await service.signInWithGoogle();
    return user != null;
  }

  Future<void> completeProfile({
    required String name,
    required String phone,
  }) {
    return service.completeProfile(
      uid: firebaseUser!.uid,
      name: name,
      phone: phone,
    );
  }

  Future<void> updateProfile({String? name, String? bio, String? photoUrl}) {
    return service.updateProfile(
      uid: firebaseUser!.uid,
      name: name,
      bio: bio,
      photoUrl: photoUrl,
    );
  }

  Future<void> signOut() => service.signOut();

  @override
  void dispose() {
    _authSub?.cancel();
    _userSub?.cancel();
    super.dispose();
  }
}

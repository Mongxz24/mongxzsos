import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/text_input_dialog.dart';
import '../../core/widgets/user_avatar.dart';
import '../../providers/auth_provider.dart';
import '../../services/storage_service.dart';
import '../history/login_history_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final StorageService _storage = StorageService();
  bool _busy = false;

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _changePhoto() async {
    final auth = context.read<AuthProvider>();
    final uid = auth.firebaseUser?.uid;
    if (uid == null) return;
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, imageQuality: 80, maxWidth: 800);
      if (x == null || !mounted) return;
      setState(() => _busy = true);
      final url = await _storage.uploadProfilePhoto(uid, File(x.path));
      await auth.updateProfile(photoUrl: url);
      _toast('Foto profil diperbarui');
    } catch (e) {
      _toast('Gagal mengganti foto: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editName(String current) async {
    final auth = context.read<AuthProvider>();
    final name = await showTextInputDialog(
      context,
      title: 'Nama',
      initial: current,
      maxLength: 30,
    );
    if (name == null || name.length < 2 || name == current) {
      if (name != null && name.length < 2) _toast('Nama minimal 2 karakter');
      return;
    }
    try {
      await auth.updateProfile(name: name);
    } catch (e) {
      _toast('Gagal menyimpan nama: $e');
    }
  }

  Future<void> _editBio(String current) async {
    final auth = context.read<AuthProvider>();
    final bio = await showTextInputDialog(
      context,
      title: 'Bio',
      initial: current,
      maxLength: 100,
      maxLines: 2,
      allowEmpty: true,
    );
    if (bio == null || bio == current) return;
    try {
      await auth.updateProfile(bio: bio);
    } catch (e) {
      _toast('Gagal menyimpan bio: $e');
    }
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        title: const Text('Keluar?'),
        content: const Text('Kamu akan keluar dari akun ini di perangkat ini.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Keluar',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (ok != true) return;
    await auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<AuthProvider>().profile;
    if (p == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      children: [
        if (_busy) const LinearProgressIndicator(minHeight: 3),
        const SizedBox(height: 24),
        Center(
          child: GestureDetector(
            onTap: _busy ? null : _changePhoto,
            child: Stack(
              children: [
                UserAvatar(photoUrl: p.photoUrl, name: p.name, radius: 56),
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: AppColors.primary,
                    child: Icon(Icons.camera_alt_rounded,
                        size: 18, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        ListTile(
          leading: const Icon(Icons.person_rounded, color: AppColors.primary),
          title: const Text('Nama'),
          subtitle: Text(p.name),
          trailing: const Icon(Icons.edit_rounded, size: 20),
          onTap: () => _editName(p.name),
        ),
        ListTile(
          leading: const Icon(Icons.info_outline_rounded, color: AppColors.primary),
          title: const Text('Bio'),
          subtitle: Text(p.bio.isEmpty ? '-' : p.bio),
          trailing: const Icon(Icons.edit_rounded, size: 20),
          onTap: () => _editBio(p.bio),
        ),
        ListTile(
          leading: const Icon(Icons.phone_rounded, color: AppColors.primary),
          title: const Text('Nomor WA'),
          subtitle: Text(p.phone == null ? '-' : '+${p.phone}'),
        ),
        ListTile(
          leading: const Icon(Icons.email_rounded, color: AppColors.primary),
          title: const Text('Email Google'),
          subtitle: Text(p.email),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.history_rounded, color: AppColors.primary),
          title: const Text('Riwayat login'),
          subtitle: const Text('Lihat dari perangkat mana akunmu masuk'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LoginHistoryScreen()),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.logout_rounded, color: AppColors.error),
          title: const Text('Keluar',
              style: TextStyle(color: AppColors.error)),
          onTap: _logout,
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

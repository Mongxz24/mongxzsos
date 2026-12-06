import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/custom_button.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/group_service.dart';
import 'group_chat_screen.dart';
import 'member_picker_screen.dart';

class CreateGroupScreen extends StatefulWidget {
  const CreateGroupScreen({super.key});

  @override
  State<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends State<CreateGroupScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final GroupService _service = GroupService();
  final List<UserModel> _members = [];
  XFile? _photo;
  Uint8List? _photoBytes;
  bool _loading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickPhoto() async {
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, imageQuality: 80, maxWidth: 800);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      setState(() {
        _photo = x;
        _photoBytes = bytes;
      });
    } catch (e) {
      _toast('Gagal memilih foto: $e');
    }
  }

  Future<void> _addMembers() async {
    final myUid = context.read<AuthProvider>().firebaseUser!.uid;
    final result = await Navigator.push<List<UserModel>>(
      context,
      MaterialPageRoute(
        builder: (_) => MemberPickerScreen(
          title: 'Pilih anggota',
          excludeUids: {myUid, ..._members.map((m) => m.uid)},
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _members.addAll(result));
  }

  Future<void> _create() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      _toast('Nama grup wajib diisi');
      return;
    }
    if (_members.isEmpty) {
      _toast('Tambahkan minimal 1 anggota');
      return;
    }
    final me = context.read<AuthProvider>().profile;
    if (me == null) return;

    setState(() => _loading = true);
    try {
      final id = await _service.createGroup(
        creator: me,
        name: name,
        memberUids: _members.map((m) => m.uid).toList(),
        photo: _photo,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => GroupChatScreen(groupId: id)),
      );
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _toast('Gagal membuat grup: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Grup baru')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: GestureDetector(
              onTap: _pickPhoto,
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 48,
                    backgroundColor: AppColors.primaryLight,
                    backgroundImage:
                        _photoBytes != null ? MemoryImage(_photoBytes!) : null,
                    child: _photoBytes == null
                        ? const Icon(Icons.groups_rounded,
                            size: 44, color: AppColors.primaryDark)
                        : null,
                  ),
                  const Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.primary,
                      child: Icon(Icons.camera_alt_rounded,
                          size: 16, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _nameCtrl,
            maxLength: 40,
            decoration: const InputDecoration(
              labelText: 'Nama grup',
              prefixIcon: Icon(Icons.edit_rounded),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('Anggota (${_members.length})',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              TextButton.icon(
                onPressed: _addMembers,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const Text('Tambah'),
              ),
            ],
          ),
          for (final m in _members)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: UserAvatar(photoUrl: m.photoUrl, name: m.name),
              title: Text(m.name),
              trailing: IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() => _members.remove(m)),
              ),
            ),
          const SizedBox(height: 20),
          const Text(
            'Kamu otomatis jadi pembuat & admin. Hanya kamu yang bisa menunjuk admin lain.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 16),
          CustomButton(
            text: 'Buat grup',
            isLoading: _loading,
            onPressed: _create,
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/phone_lookup_dialog.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';

/// Pilih anggota dari orang yang pernah kamu chat, atau cari lewat nomor WA.
/// Mengembalikan List<UserModel> lewat Navigator.pop.
class MemberPickerScreen extends StatefulWidget {
  final String title;
  final Set<String> excludeUids; // yang sudah jadi anggota / diri sendiri

  const MemberPickerScreen({
    super.key,
    required this.title,
    this.excludeUids = const {},
  });

  @override
  State<MemberPickerScreen> createState() => _MemberPickerScreenState();
}

class _MemberPickerScreenState extends State<MemberPickerScreen> {
  final Map<String, UserModel> _candidates = {};
  final Set<String> _selected = {};
  bool _loading = true;
  late final String _myUid;

  @override
  void initState() {
    super.initState();
    _myUid = context.read<AuthProvider>().firebaseUser!.uid;
    _loadCandidates();
  }

  Future<void> _loadCandidates() async {
    try {
      final service = context.read<AuthProvider>().service;
      final ids = context
          .read<ChatProvider>()
          .partnerIds
          .where((id) => id != _myUid && !widget.excludeUids.contains(id));
      final users = await service.getUsers(ids);
      if (!mounted) return;
      setState(() {
        for (final u in users) {
          _candidates[u.uid] = u;
        }
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addByPhone() async {
    final user = await showPhoneLookupDialog(context, myUid: _myUid);
    if (user == null || !mounted) return;
    if (widget.excludeUids.contains(user.uid)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dia sudah ada di grup')),
      );
      return;
    }
    setState(() {
      _candidates[user.uid] = user;
      _selected.add(user.uid);
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = _candidates.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          TextButton(
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.pop(
                      context,
                      _selected.map((id) => _candidates[id]!).toList(),
                    ),
            child: Text('Pilih (${_selected.length})'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primary,
                    child: Icon(Icons.person_add_alt_1_rounded, color: Colors.white),
                  ),
                  title: const Text('Tambah lewat nomor WA'),
                  onTap: _addByPhone,
                ),
                const Divider(height: 1),
                if (list.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        'Belum ada kontak dari chat.\nTambah lewat nomor WA di atas.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                for (final u in list)
                  CheckboxListTile(
                    value: _selected.contains(u.uid),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _selected.add(u.uid);
                      } else {
                        _selected.remove(u.uid);
                      }
                    }),
                    secondary: UserAvatar(photoUrl: u.photoUrl, name: u.name),
                    title: Text(u.name),
                    subtitle: Text(u.bio,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    activeColor: AppColors.primary,
                  ),
              ],
            ),
    );
  }
}

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/text_input_dialog.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/group_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/group_service.dart';
import 'member_picker_screen.dart';

/// Info grup: anggota, admin, tambah/keluarkan anggota, ganti nama & foto.
/// - Pembuat grup: boleh menunjuk / mencabut admin.
/// - Admin: boleh tambah anggota, keluarkan anggota biasa, ganti nama & foto.
class GroupInfoScreen extends StatefulWidget {
  final String groupId;

  const GroupInfoScreen({super.key, required this.groupId});

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  final GroupService _service = GroupService();
  late final String _myUid;
  late final AuthService _authService;

  StreamSubscription<GroupModel?>? _sub;
  GroupModel? _group;
  bool _loaded = false;
  final Map<String, UserModel> _users = {};
  String _membersKey = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _myUid = auth.firebaseUser!.uid;
    _authService = auth.service;

    _sub = _service.groupStream(widget.groupId).listen(
      (g) {
        if (!mounted) return;
        setState(() {
          _group = g;
          _loaded = true;
        });
        if (g != null) _loadUsers(g);
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() => _loaded = true);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _loadUsers(GroupModel g) async {
    final key = (List<String>.from(g.members)..sort()).join(',');
    if (key == _membersKey) return;
    _membersKey = key;
    try {
      final users = await _authService.getUsers(g.members);
      if (!mounted) return;
      setState(() {
        _users
          ..clear()
          ..addEntries(users.map((u) => MapEntry(u.uid, u)));
      });
    } catch (_) {
      _membersKey = ''; // coba lagi pada update berikutnya
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      _toast('Gagal: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ya')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _rename(GroupModel g) async {
    final name = await showTextInputDialog(
      context,
      title: 'Nama grup',
      initial: g.name,
    );
    if (name == null || name.isEmpty || name == g.name) return;
    await _run(() => _service.renameGroup(g.id, name));
  }

  Future<void> _changePhoto(GroupModel g) async {
    final x = await ImagePicker().pickImage(
        source: ImageSource.gallery, imageQuality: 80, maxWidth: 800);
    if (x == null) return;
    await _run(() => _service.changePhoto(g.id, File(x.path)));
  }

  Future<void> _addMembers(GroupModel g) async {
    final result = await Navigator.push<List<UserModel>>(
      context,
      MaterialPageRoute(
        builder: (_) => MemberPickerScreen(
          title: 'Tambah anggota',
          excludeUids: g.members.toSet(),
        ),
      ),
    );
    if (result == null || result.isEmpty) return;
    await _run(() => _service.addMembers(g.id, result.map((u) => u.uid).toList()));
  }

  Future<void> _onMemberAction(GroupModel g, UserModel u, String action) async {
    switch (action) {
      case 'promote':
        await _run(() => _service.setAdmin(g.id, u.uid, true));
        break;
      case 'revoke':
        await _run(() => _service.setAdmin(g.id, u.uid, false));
        break;
      case 'remove':
        if (await _confirm('Keluarkan ${u.name} dari grup?')) {
          await _run(() => _service.removeMember(g.id, u.uid));
        }
        break;
    }
  }

  List<PopupMenuEntry<String>> _menuFor(GroupModel g, String targetUid) {
    final iAmCreator = g.isCreator(_myUid);
    final iAmAdmin = g.isAdmin(_myUid);
    final targetIsAdmin = g.isAdmin(targetUid);
    final items = <PopupMenuEntry<String>>[];

    if (iAmCreator) {
      items.add(PopupMenuItem(
        value: targetIsAdmin ? 'revoke' : 'promote',
        child: Text(targetIsAdmin ? 'Cabut status admin' : 'Jadikan admin'),
      ));
      items.add(const PopupMenuItem(value: 'remove', child: Text('Keluarkan')));
    } else if (iAmAdmin && !targetIsAdmin) {
      items.add(const PopupMenuItem(value: 'remove', child: Text('Keluarkan')));
    }
    return items;
  }

  String _roleLabel(GroupModel g, String uid) {
    if (g.isCreator(uid)) return 'Pembuat grup • Admin';
    if (g.admins.contains(uid)) return 'Admin';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final g = _group;

    if (!_loaded) {
      return Scaffold(
        appBar: AppBar(title: const Text('Info grup')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (g == null || !g.isMember(_myUid)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Info grup')),
        body: const Center(child: Text('Grup tidak tersedia')),
      );
    }

    final iAmAdmin = g.isAdmin(_myUid);

    // Urutan: pembuat, admin, lalu anggota lain (A-Z)
    final memberIds = List<String>.from(g.members)
      ..sort((a, b) {
        int rank(String id) => g.isCreator(id) ? 0 : (g.admins.contains(id) ? 1 : 2);
        final r = rank(a).compareTo(rank(b));
        if (r != 0) return r;
        final na = _users[a]?.name.toLowerCase() ?? '';
        final nb = _users[b]?.name.toLowerCase() ?? '';
        return na.compareTo(nb);
      });

    return Scaffold(
      appBar: AppBar(title: const Text('Info grup')),
      body: Stack(
        children: [
          ListView(
            children: [
              const SizedBox(height: 20),
              Center(
                child: GestureDetector(
                  onTap: iAmAdmin ? () => _changePhoto(g) : null,
                  child: Stack(
                    children: [
                      UserAvatar(
                        photoUrl: g.photoUrl,
                        name: g.name,
                        radius: 52,
                        fallbackIcon: Icons.groups_rounded,
                      ),
                      if (iAmAdmin)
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
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      g.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (iAmAdmin)
                    IconButton(
                      icon: const Icon(Icons.edit_rounded, size: 20),
                      onPressed: () => _rename(g),
                    ),
                ],
              ),
              Center(
                child: Text('${g.members.length} anggota',
                    style: const TextStyle(color: AppColors.textSecondary)),
              ),
              const SizedBox(height: 12),
              if (iAmAdmin)
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primary,
                    child: Icon(Icons.person_add_alt_1_rounded,
                        color: Colors.white),
                  ),
                  title: const Text('Tambah anggota'),
                  onTap: () => _addMembers(g),
                ),
              const Divider(height: 1),
              for (final id in memberIds)
                Builder(builder: (context) {
                  final u = _users[id];
                  final name = u?.name ?? 'Memuat...';
                  final role = _roleLabel(g, id);
                  final isMe = id == _myUid;
                  final menu = (isMe || g.isCreator(id))
                      ? <PopupMenuEntry<String>>[]
                      : _menuFor(g, id);
                  return ListTile(
                    leading: UserAvatar(photoUrl: u?.photoUrl, name: name),
                    title: Text(isMe ? '$name (Kamu)' : name),
                    subtitle: role.isEmpty
                        ? (u == null
                            ? null
                            : Text(u.bio,
                                maxLines: 1, overflow: TextOverflow.ellipsis))
                        : Text(role,
                            style: const TextStyle(
                                color: AppColors.primaryDark,
                                fontWeight: FontWeight.w500)),
                    trailing: (menu.isEmpty || u == null)
                        ? null
                        : PopupMenuButton<String>(
                            onSelected: (a) => _onMemberAction(g, u, a),
                            itemBuilder: (_) => menu,
                          ),
                  );
                }),
              const SizedBox(height: 24),
            ],
          ),
          if (_busy)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: LinearProgressIndicator(minHeight: 3),
            ),
        ],
      ),
    );
  }
}

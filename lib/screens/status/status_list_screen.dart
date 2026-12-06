import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/text_input_dialog.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/status_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../services/status_service.dart';
import 'status_view_screen.dart';

class StatusListScreen extends StatefulWidget {
  const StatusListScreen({super.key});

  @override
  State<StatusListScreen> createState() => _StatusListScreenState();
}

class _StatusListScreenState extends State<StatusListScreen> {
  final StatusService _service = StatusService();
  late final Stream<List<StatusModel>> _stream;
  late final String _myUid;
  bool _posting = false;

  @override
  void initState() {
    super.initState();
    _myUid = context.read<AuthProvider>().firebaseUser!.uid;
    _stream = _service.activeStatuses();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _addTextStatus() async {
    final me = context.read<AuthProvider>().profile;
    if (me == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _TextStatusScreen(me: me)),
    );
  }

  Future<void> _addPhotoStatus(ImageSource source) async {
    final me = context.read<AuthProvider>().profile;
    if (me == null) return;
    try {
      final x = await ImagePicker()
          .pickImage(source: source, imageQuality: 80, maxWidth: 1600);
      if (x == null || !mounted) return;
      final caption = await showTextInputDialog(
        context,
        title: 'Keterangan (opsional)',
        maxLength: 100,
        allowEmpty: true,
      );
      if (caption == null || !mounted) return; // batal
      setState(() => _posting = true);
      await _service.postImage(user: me, image: File(x.path), caption: caption);
      _toast('Status terkirim');
    } catch (e) {
      _toast('Gagal membuat status: $e');
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  void _showAddMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.text_fields_rounded),
              title: const Text('Status teks'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addTextStatus();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_rounded),
              title: const Text('Foto dari kamera'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addPhotoStatus(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_rounded),
              title: const Text('Foto dari galeri'),
              onTap: () {
                Navigator.pop(sheetContext);
                _addPhotoStatus(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _open(List<StatusModel> list) {
    var start = list.indexWhere((s) => !s.isViewedBy(_myUid));
    if (start < 0) start = 0;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StatusViewScreen(statuses: list, startIndex: start),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final partners = context.watch<ChatProvider>().partnerIds;
    final me = context.watch<AuthProvider>().profile;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: _posting ? null : _showAddMenu,
        child: const Icon(Icons.add_rounded),
      ),
      body: StreamBuilder<List<StatusModel>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Gagal memuat status'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          // Kelompokkan per pengguna: milik saya + teman yang pernah chat
          final grouped = <String, List<StatusModel>>{};
          for (final s in snap.data!) {
            if (s.isExpired) continue;
            if (s.userId != _myUid && !partners.contains(s.userId)) continue;
            grouped.putIfAbsent(s.userId, () => []).add(s);
          }
          for (final list in grouped.values) {
            list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
          }
          final mine = grouped[_myUid];
          final others = grouped.entries.where((e) => e.key != _myUid).toList()
            ..sort((a, b) =>
                b.value.last.createdAt.compareTo(a.value.last.createdAt));

          return ListView(
            children: [
              if (_posting) const LinearProgressIndicator(minHeight: 3),
              ListTile(
                leading: Stack(
                  children: [
                    UserAvatar(
                        photoUrl: me?.photoUrl, name: me?.name ?? '', radius: 26),
                    const Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 9,
                        backgroundColor: AppColors.primary,
                        child: Icon(Icons.add, size: 13, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                title: const Text('Status saya',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(mine == null
                    ? 'Ketuk untuk menambah status'
                    : '${mine.length} status • ${formatChatTime(mine.last.createdAt)}'),
                onTap: mine == null ? _showAddMenu : () => _open(mine),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Text('Pembaruan terbaru',
                    style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600)),
              ),
              if (others.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'Belum ada status dari temanmu',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ),
              for (final e in others)
                Builder(builder: (context) {
                  final list = e.value;
                  final latest = list.last;
                  final allViewed = list.every((s) => s.isViewedBy(_myUid));
                  return ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: allViewed ? AppColors.border : AppColors.primary,
                          width: 2.5,
                        ),
                      ),
                      child: UserAvatar(
                        photoUrl: latest.userPhoto,
                        name: latest.userName,
                        radius: 24,
                      ),
                    ),
                    title: Text(latest.userName,
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(formatChatTime(latest.createdAt)),
                    onTap: () => _open(list),
                  );
                }),
              const SizedBox(height: 80),
            ],
          );
        },
      ),
    );
  }
}

/// Layar membuat status teks dengan latar warna.
class _TextStatusScreen extends StatefulWidget {
  final UserModel me;
  const _TextStatusScreen({required this.me});

  @override
  State<_TextStatusScreen> createState() => _TextStatusScreenState();
}

class _TextStatusScreenState extends State<_TextStatusScreen> {
  final TextEditingController _ctrl = TextEditingController();
  final StatusService _service = StatusService();
  int _colorIndex = 0;
  bool _sending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await _service.postText(
        user: widget.me,
        text: text,
        bgColor: AppColors.statusColors[_colorIndex],
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat status: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Color(AppColors.statusColors[_colorIndex]);
    return Scaffold(
      backgroundColor: color,
      appBar: AppBar(
        backgroundColor: color,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.palette_rounded),
            onPressed: () => setState(() =>
                _colorIndex = (_colorIndex + 1) % AppColors.statusColors.length),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            maxLength: 200,
            maxLines: null,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 28),
            cursorColor: Colors.white,
            decoration: const InputDecoration(
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              counterStyle: TextStyle(color: Colors.white70),
              hintText: 'Ketik status',
              hintStyle: TextStyle(color: Colors.white70),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.white,
        foregroundColor: color,
        onPressed: _sending ? null : _send,
        child: _sending
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : const Icon(Icons.send_rounded),
      ),
    );
  }
}

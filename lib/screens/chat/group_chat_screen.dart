import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/chat_input_bar.dart';
import '../../core/widgets/message_bubble.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/group_model.dart';
import '../../models/message_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/group_service.dart';
import 'group_info_screen.dart';

class GroupChatScreen extends StatefulWidget {
  final String groupId;

  const GroupChatScreen({super.key, required this.groupId});

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final GroupService _service = GroupService();
  late final String _myUid;
  late final UserModel _me;

  StreamSubscription<GroupModel?>? _groupSub;
  StreamSubscription<List<MessageModel>>? _msgSub;
  GroupModel? _group;
  bool _groupLoaded = false;
  List<MessageModel> _messages = [];
  String? _error;
  ReplyInfo? _replyTo;
  int _uploading = 0;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _myUid = auth.firebaseUser!.uid;
    _me = auth.profile!;

    _groupSub = _service.groupStream(widget.groupId).listen(
      (g) {
        if (!mounted) return;
        setState(() {
          _group = g;
          _groupLoaded = true;
        });
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _groupLoaded = true;
          _error = 'Tidak bisa membuka grup (mungkin kamu sudah dikeluarkan).';
        });
      },
    );

    _msgSub = _service.messagesStream(widget.groupId).listen(
      (msgs) {
        if (!mounted) return;
        setState(() => _messages = msgs);
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() => _error = 'Gagal memuat pesan grup.');
      },
    );
  }

  @override
  void dispose() {
    _groupSub?.cancel();
    _msgSub?.cancel();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _sendText(String text) async {
    final reply = _replyTo;
    setState(() => _replyTo = null);
    try {
      await _service.sendText(
        groupId: widget.groupId,
        me: _me,
        text: text,
        replyTo: reply,
      );
    } catch (e) {
      _toast('Gagal mengirim: $e');
    }
  }

  Future<void> _sendSticker(String emoji) async {
    final reply = _replyTo;
    setState(() => _replyTo = null);
    try {
      await _service.sendSticker(
        groupId: widget.groupId,
        me: _me,
        emoji: emoji,
        replyTo: reply,
      );
    } catch (e) {
      _toast('Gagal mengirim stiker: $e');
    }
  }

  Future<void> _sendMedia(
      XFile file, MessageType type, int? durationMs, String? ext) async {
    final reply = _replyTo;
    setState(() {
      _replyTo = null;
      _uploading++;
    });
    try {
      await _service.sendMedia(
        groupId: widget.groupId,
        me: _me,
        file: file,
        type: type,
        durationMs: durationMs,
        ext: ext,
        replyTo: reply,
      );
    } catch (e) {
      _toast('Gagal mengirim: $e');
    } finally {
      if (mounted) setState(() => _uploading--);
    }
  }

  void _showMessageMenu(MessageModel m) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: const Text('Balas'),
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() {
                  _replyTo = ReplyInfo(
                    messageId: m.id,
                    senderId: m.senderId,
                    senderName: m.senderName,
                    text: m.preview,
                    type: m.type,
                  );
                });
              },
            ),
            if (m.type == MessageType.text)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Salin'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  Clipboard.setData(ClipboardData(text: m.text));
                  _toast('Pesan disalin');
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    if (!_groupLoaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_messages.isEmpty) {
      return const Center(
        child: Text('Belum ada pesan di grup ini',
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _messages.length,
      itemBuilder: (context, i) {
        final m = _messages[i];
        return MessageBubble(
          key: ValueKey(m.id),
          message: m,
          isMine: m.senderId == _myUid,
          myUid: _myUid,
          showSenderName: true,
          showTicks: false,
          onLongPress: () => _showMessageMenu(m),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = _group;
    final canSend = g != null && g.isMember(_myUid) && _error == null;

    return Scaffold(
      backgroundColor: AppColors.chatBackground,
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: g == null
              ? null
              : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GroupInfoScreen(groupId: widget.groupId),
                    ),
                  ),
          child: Row(
            children: [
              UserAvatar(
                photoUrl: g?.photoUrl,
                name: g?.name ?? '',
                radius: 18,
                fallbackIcon: Icons.groups_rounded,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g?.name ?? 'Grup',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600)),
                    if (g != null)
                      Text('${g.members.length} anggota',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _buildBody()),
          if (_uploading > 0) const LinearProgressIndicator(minHeight: 3),
          if (canSend)
            ChatInputBar(
              myUid: _myUid,
              replyTo: _replyTo,
              onCancelReply: () => setState(() => _replyTo = null),
              onSendText: _sendText,
              onSendMedia: _sendMedia,
              onSendSticker: _sendSticker,
            ),
        ],
      ),
    );
  }
}

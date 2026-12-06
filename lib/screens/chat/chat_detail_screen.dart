import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/chat_input_bar.dart';
import '../../core/widgets/message_bubble.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/message_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/chat_service.dart';

class ChatDetailScreen extends StatefulWidget {
  final UserModel otherUser;

  const ChatDetailScreen({super.key, required this.otherUser});

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final ChatService _service = ChatService();
  late final String _myUid;
  late final String _myName;
  late final String _chatId;
  late final Stream<UserModel?> _otherStream;

  StreamSubscription<List<MessageModel>>? _sub;
  List<MessageModel> _messages = [];
  bool _loading = true;
  String? _error;
  ReplyInfo? _replyTo;
  int _uploading = 0;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _myUid = auth.firebaseUser!.uid;
    _myName = auth.profile?.name ?? '';
    _chatId = ChatService.chatIdFor(_myUid, widget.otherUser.uid);
    _otherStream = auth.service.userStream(widget.otherUser.uid);

    _service.resetUnread(_chatId, _myUid);
    _sub = _service.messagesStream(_chatId).listen(
      (msgs) {
        if (!mounted) return;
        setState(() {
          _messages = msgs;
          _loading = false;
          _error = null;
        });
        final unreadIds = msgs
            .where((m) => m.senderId != _myUid && !m.isRead)
            .map((m) => m.id)
            .toList();
        if (unreadIds.isNotEmpty) {
          _service.markIncomingRead(_chatId, unreadIds);
          _service.resetUnread(_chatId, _myUid);
        }
      },
      onError: (Object e) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'Gagal memuat chat: $e';
        });
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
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
        chatId: _chatId,
        myUid: _myUid,
        otherUid: widget.otherUser.uid,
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
        chatId: _chatId,
        myUid: _myUid,
        otherUid: widget.otherUser.uid,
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
        chatId: _chatId,
        myUid: _myUid,
        otherUid: widget.otherUser.uid,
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
                    senderName: m.senderId == _myUid
                        ? _myName
                        : widget.otherUser.name,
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
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    if (_messages.isEmpty) {
      return const Center(
        child: Text('Belum ada pesan. Sapa dulu yuk 👋',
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
          onLongPress: () => _showMessageMenu(m),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.chatBackground,
      appBar: AppBar(
        titleSpacing: 0,
        title: StreamBuilder<UserModel?>(
          stream: _otherStream,
          initialData: widget.otherUser,
          builder: (context, snap) {
            final u = snap.data ?? widget.otherUser;
            final presence = presenceText(u.isOnline, u.lastSeen);
            return Row(
              children: [
                UserAvatar(photoUrl: u.photoUrl, name: u.name, radius: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(u.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                      if (presence.isNotEmpty)
                        Text(presence,
                            style: TextStyle(
                                fontSize: 12,
                                color: u.isOnline
                                    ? AppColors.success
                                    : AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _buildBody()),
          if (_uploading > 0) const LinearProgressIndicator(minHeight: 3),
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

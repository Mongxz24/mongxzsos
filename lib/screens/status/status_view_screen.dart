import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/user_avatar.dart';
import '../../models/message_model.dart';
import '../../models/status_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/chat_service.dart';
import '../../services/status_service.dart';

/// Melihat status seperti story: otomatis lanjut tiap 5 detik,
/// ketuk kiri/kanan untuk pindah, bisa suka dan balas.
class StatusViewScreen extends StatefulWidget {
  final List<StatusModel> statuses;
  final int startIndex;

  const StatusViewScreen({
    super.key,
    required this.statuses,
    this.startIndex = 0,
  });

  @override
  State<StatusViewScreen> createState() => _StatusViewScreenState();
}

class _StatusViewScreenState extends State<StatusViewScreen>
    with SingleTickerProviderStateMixin {
  final StatusService _statusService = StatusService();
  final ChatService _chatService = ChatService();
  late final AuthService _authService;
  late final AnimationController _anim;
  late final String _myUid;
  final TextEditingController _replyCtrl = TextEditingController();
  final FocusNode _focus = FocusNode();
  final Map<String, bool> _likeOverride = {};
  final Set<String> _viewedMarked = {};
  int _index = 0;

  StatusModel get _current => widget.statuses[_index];
  bool get _isMine => _current.userId == _myUid;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _myUid = auth.firebaseUser!.uid;
    _authService = auth.service;

    final last = widget.statuses.length - 1;
    _index = widget.startIndex.clamp(0, last < 0 ? 0 : last);

    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) _next();
      });

    _focus.addListener(() {
      if (_focus.hasFocus) {
        _anim.stop();
      } else if (mounted) {
        _anim.forward();
      }
    });

    if (widget.statuses.isNotEmpty) _startCurrent();
  }

  @override
  void dispose() {
    _anim.dispose();
    _replyCtrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _startCurrent() {
    _anim.forward(from: 0);
    _markViewed();
  }

  Future<void> _markViewed() async {
    final s = _current;
    if (s.userId == _myUid || s.isViewedBy(_myUid)) return;
    if (!_viewedMarked.add(s.id)) return;
    try {
      await _statusService.markViewed(s.id, _myUid);
    } catch (_) {
      // gagal menandai dilihat bukan masalah besar
    }
  }

  void _next() {
    if (!mounted) return;
    if (_index < widget.statuses.length - 1) {
      setState(() => _index++);
      _startCurrent();
    } else {
      Navigator.pop(context);
    }
  }

  void _prev() {
    if (_index > 0) {
      setState(() => _index--);
      _startCurrent();
    } else {
      _anim.forward(from: 0);
    }
  }

  bool _liked(StatusModel s) => _likeOverride[s.id] ?? s.isLikedBy(_myUid);

  Future<void> _toggleLike() async {
    final s = _current;
    final newValue = !_liked(s);
    setState(() => _likeOverride[s.id] = newValue);
    try {
      await _statusService.setLike(s.id, _myUid, newValue);
    } catch (e) {
      if (!mounted) return;
      setState(() => _likeOverride[s.id] = !newValue);
      _toast('Gagal menyukai status');
    }
  }

  Future<void> _sendReply() async {
    final text = _replyCtrl.text.trim();
    if (text.isEmpty) return;
    final s = _current;
    _replyCtrl.clear();
    FocusScope.of(context).unfocus();
    try {
      await _chatService.sendText(
        chatId: ChatService.chatIdFor(_myUid, s.userId),
        myUid: _myUid,
        otherUid: s.userId,
        text: text,
        replyTo: ReplyInfo(
          messageId: s.id,
          senderId: s.userId,
          senderName: s.userName,
          text: s.isImage ? '📷 Status foto' : 'Status: ${s.text ?? ''}',
          type: s.isImage ? MessageType.image : MessageType.text,
        ),
      );
      _toast('Balasan terkirim');
    } catch (e) {
      _toast('Gagal membalas: $e');
    }
  }

  Future<void> _showViewers() async {
    final s = _current;
    _anim.stop();
    final future = _authService.getUsers(s.viewers);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      builder: (_) => SafeArea(
        child: FutureBuilder<List<UserModel>>(
          future: future,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final users = snap.data!;
            if (users.isEmpty) {
              return const SizedBox(
                height: 160,
                child: Center(child: Text('Belum ada yang melihat')),
              );
            }
            return ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Dilihat ${users.length} • Suka ${s.likes.length}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                for (final u in users)
                  ListTile(
                    leading: UserAvatar(photoUrl: u.photoUrl, name: u.name),
                    title: Text(u.name),
                    trailing: s.likes.contains(u.uid)
                        ? const Icon(Icons.favorite_rounded,
                            color: AppColors.error)
                        : null,
                  ),
              ],
            );
          },
        ),
      ),
    );
    if (mounted && !_focus.hasFocus) _anim.forward();
  }

  Widget _buildContent(StatusModel s) {
    if (s.isImage) {
      return Stack(
        fit: StackFit.expand,
        children: [
          CachedNetworkImage(
            imageUrl: s.imageUrl!,
            fit: BoxFit.contain,
            placeholder: (context, url) =>
                const Center(child: CircularProgressIndicator()),
            errorWidget: (context, url, error) => const Center(
              child: Icon(Icons.broken_image_rounded,
                  color: Colors.white, size: 56),
            ),
          ),
          if (s.text != null && s.text!.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: Colors.black54,
                padding: const EdgeInsets.all(14),
                child: Text(
                  s.text!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
        ],
      );
    }
    return Container(
      color: Color(s.bgColor),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(28),
      child: Text(
        s.text ?? '',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildProgressBars() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          for (var i = 0; i < widget.statuses.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: i == _index
                    ? AnimatedBuilder(
                        animation: _anim,
                        builder: (context, _) => LinearProgressIndicator(
                          value: _anim.value,
                          minHeight: 3,
                          backgroundColor: Colors.white24,
                          color: Colors.white,
                        ),
                      )
                    : LinearProgressIndicator(
                        value: i < _index ? 1.0 : 0.0,
                        minHeight: 3,
                        backgroundColor: Colors.white24,
                        color: Colors.white,
                      ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(StatusModel s) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          UserAvatar(photoUrl: s.userPhoto, name: s.userName, radius: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isMine ? 'Status saya' : s.userName,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600),
                ),
                Text(
                  formatChatTime(s.createdAt) == formatClock(s.createdAt)
                      ? 'Hari ini ${formatClock(s.createdAt)}'
                      : formatDateTimeFull(s.createdAt),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          if (_isMine)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
              onPressed: _deleteCurrent,
            ),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteCurrent() async {
    final s = _current;
    _anim.stop();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.background,
        content: const Text('Hapus status ini?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (!mounted) return;
    if (ok != true) {
      _anim.forward();
      return;
    }
    try {
      await _statusService.delete(s.id);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _toast('Gagal menghapus: $e');
      _anim.forward();
    }
  }

  Widget _buildBottomBar(StatusModel s) {
    if (_isMine) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: TextButton.icon(
            onPressed: _showViewers,
            icon: const Icon(Icons.visibility_rounded, color: Colors.white),
            label: Text(
              '${s.viewers.length} dilihat • ${s.likes.length} suka',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      );
    }
    final liked = _liked(s);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _replyCtrl,
                focusNode: _focus,
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                onSubmitted: (_) => _sendReply(),
                decoration: InputDecoration(
                  hintText: 'Balas status...',
                  hintStyle: const TextStyle(color: Colors.white60),
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white12,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: Icon(
                liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                color: liked ? AppColors.error : Colors.white,
              ),
              onPressed: _toggleLike,
            ),
            IconButton(
              icon: const Icon(Icons.send_rounded, color: Colors.white),
              onPressed: _sendReply,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.statuses.isEmpty) {
      return const Scaffold(body: Center(child: Text('Tidak ada status')));
    }
    final s = _current;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildProgressBars(),
            _buildHeader(s),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  final width = MediaQuery.of(context).size.width;
                  if (d.localPosition.dx < width / 3) {
                    _prev();
                  } else {
                    _next();
                  }
                },
                child: _buildContent(s),
              ),
            ),
            _buildBottomBar(s),
          ],
        ),
      ),
    );
  }
}

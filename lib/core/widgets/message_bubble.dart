import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../models/message_model.dart';
import '../../screens/chat/media_viewer_screen.dart';
import '../constants/app_colors.dart';
import '../utils/time_utils.dart';

class MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMine;
  final String myUid;
  final bool showSenderName; // grup: tampilkan nama pengirim
  final bool showTicks; // centang terkirim/dibaca (1v1 saja)
  final VoidCallback? onLongPress;

  const MessageBubble({
    super.key,
    required this.message,
    required this.isMine,
    required this.myUid,
    this.showSenderName = false,
    this.showTicks = true,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth = MediaQuery.of(context).size.width * 0.75;
    final isSticker = message.type == MessageType.sticker;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          padding: isSticker
              ? const EdgeInsets.all(4)
              : const EdgeInsets.fromLTRB(10, 7, 10, 5),
          decoration: isSticker && message.replyTo == null
              ? null
              : BoxDecoration(
                  color: isMine ? AppColors.bubbleMine : AppColors.bubbleOther,
                  border: isMine ? null : Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(14),
                    topRight: const Radius.circular(14),
                    bottomLeft: Radius.circular(isMine ? 14 : 4),
                    bottomRight: Radius.circular(isMine ? 4 : 14),
                  ),
                ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showSenderName && !isMine && message.senderName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    message.senderName,
                    style: const TextStyle(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              if (message.replyTo != null) _ReplyPreview(reply: message.replyTo!, myUid: myUid),
              _buildContent(context),
              const SizedBox(height: 2),
              Align(
                alignment: Alignment.bottomRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      formatClock(message.createdAt),
                      style: const TextStyle(
                          fontSize: 10.5, color: AppColors.textSecondary),
                    ),
                    if (isMine && showTicks) ...[
                      const SizedBox(width: 3),
                      Icon(
                        message.isRead ? Icons.done_all_rounded : Icons.done_rounded,
                        size: 14,
                        color: message.isRead
                            ? AppColors.primary
                            : AppColors.textSecondary,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    switch (message.type) {
      case MessageType.text:
        return Text(
          message.text,
          style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
        );
      case MessageType.sticker:
        return Text(message.text, style: const TextStyle(fontSize: 64));
      case MessageType.image:
        final url = message.mediaUrl;
        if (url == null) return const Text('Foto tidak tersedia');
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MediaViewerScreen(url: url, isVideo: false),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CachedNetworkImage(
              imageUrl: url,
              width: 230,
              height: 230,
              fit: BoxFit.cover,
              placeholder: (context, url) => Container(
                width: 230,
                height: 230,
                color: AppColors.surface,
                child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              errorWidget: (context, url, error) => Container(
                width: 230,
                height: 230,
                color: AppColors.surface,
                child: const Icon(Icons.broken_image_rounded,
                    color: AppColors.textSecondary),
              ),
            ),
          ),
        );
      case MessageType.video:
        final url = message.mediaUrl;
        if (url == null) return const Text('Video tidak tersedia');
        return GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => MediaViewerScreen(url: url, isVideo: true),
            ),
          ),
          child: Container(
            width: 230,
            height: 150,
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Center(
              child: Icon(Icons.play_circle_fill_rounded,
                  color: Colors.white, size: 56),
            ),
          ),
        );
      case MessageType.audio:
        final url = message.mediaUrl;
        if (url == null) return const Text('Pesan suara tidak tersedia');
        return VoiceNotePlayer(
          key: ValueKey('vn_${message.id}'),
          url: url,
          durationMs: message.durationMs ?? 0,
        );
    }
  }
}

class _ReplyPreview extends StatelessWidget {
  final ReplyInfo reply;
  final String myUid;
  const _ReplyPreview({required this.reply, required this.myUid});

  @override
  Widget build(BuildContext context) {
    final who = reply.senderId == myUid
        ? 'Kamu'
        : (reply.senderName.isEmpty ? 'Pesan' : reply.senderName);
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: const Border(
          left: BorderSide(color: AppColors.primary, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            who,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          Text(
            reply.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// Pemutar voice note sederhana.
class VoiceNotePlayer extends StatefulWidget {
  final String url;
  final int durationMs;

  const VoiceNotePlayer({super.key, required this.url, required this.durationMs});

  @override
  State<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> {
  final AudioPlayer _player = AudioPlayer();
  final List<StreamSubscription<dynamic>> _subs = [];
  bool _playing = false;
  bool _started = false;
  Duration _position = Duration.zero;
  Duration _total = Duration.zero;

  @override
  void initState() {
    super.initState();
    _total = Duration(milliseconds: widget.durationMs);
    _subs.add(_player.onPlayerStateChanged.listen((s) {
      if (!mounted) return;
      setState(() => _playing = s == PlayerState.playing);
    }));
    _subs.add(_player.onPositionChanged.listen((p) {
      if (!mounted) return;
      setState(() => _position = p);
    }));
    _subs.add(_player.onDurationChanged.listen((d) {
      if (!mounted || d == Duration.zero) return;
      setState(() => _total = d);
    }));
    _subs.add(_player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() {
        _started = false;
        _playing = false;
        _position = Duration.zero;
      });
    }));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_playing) {
        await _player.pause();
      } else if (_started) {
        await _player.resume();
      } else {
        _started = true;
        await _player.play(UrlSource(widget.url));
      }
    } catch (_) {
      _started = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Gagal memutar pesan suara')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = _total.inMilliseconds == 0
        ? 0.0
        : (_position.inMilliseconds / _total.inMilliseconds).clamp(0.0, 1.0);
    return SizedBox(
      width: 200,
      child: Row(
        children: [
          InkWell(
            onTap: _toggle,
            customBorder: const CircleBorder(),
            child: Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  backgroundColor: AppColors.border,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 4),
                Text(
                  formatDuration(_playing || _position > Duration.zero ? _position : _total),
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

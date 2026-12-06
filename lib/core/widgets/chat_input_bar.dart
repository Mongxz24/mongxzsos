import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../../models/message_model.dart';
import '../constants/app_colors.dart';
import '../utils/time_utils.dart';

const List<String> kStickers = [
  '😀', '😂', '🥹', '😍', '😎', '🤔', '😭', '😡',
  '👍', '👎', '🙏', '👏', '💪', '🔥', '❤️', '💔',
  '🎉', '🎮', '🍕', '☕', '🐱', '🐶', '🌈', '⭐',
];

/// Kolom input chat: teks, kamera/galeri, stiker, dan rekam voice note.
/// Dipakai bersama oleh chat 1v1 dan grup.
class ChatInputBar extends StatefulWidget {
  final String myUid;
  final Future<void> Function(String text) onSendText;
  final Future<void> Function(
      XFile file, MessageType type, int? durationMs, String? ext) onSendMedia;
  final Future<void> Function(String emoji) onSendSticker;
  final ReplyInfo? replyTo;
  final VoidCallback onCancelReply;

  const ChatInputBar({
    super.key,
    required this.myUid,
    required this.onSendText,
    required this.onSendMedia,
    required this.onSendSticker,
    required this.replyTo,
    required this.onCancelReply,
  });

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final TextEditingController _ctrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final AudioRecorder _recorder = AudioRecorder();

  bool _hasText = false;
  bool _recording = false;
  int _seconds = 0;
  Timer? _timer;
  String? _recordPath;
  String _recordExt = 'm4a';

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(() {
      final has = _ctrl.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    _recorder.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ---------------------------------------------------------------- TEKS

  Future<void> _sendText() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    await widget.onSendText(text);
  }

  // --------------------------------------------------------------- MEDIA

  Future<void> _pick(String kind) async {
    try {
      XFile? file;
      var type = MessageType.image;
      switch (kind) {
        case 'camera_photo':
          file = await _picker.pickImage(
              source: ImageSource.camera, imageQuality: 80, maxWidth: 1600);
          break;
        case 'camera_video':
          file = await _picker.pickVideo(
              source: ImageSource.camera,
              maxDuration: const Duration(minutes: 2));
          type = MessageType.video;
          break;
        case 'gallery_photo':
          file = await _picker.pickImage(
              source: ImageSource.gallery, imageQuality: 80, maxWidth: 1600);
          break;
        case 'gallery_video':
          file = await _picker.pickVideo(source: ImageSource.gallery);
          type = MessageType.video;
          break;
      }
      if (file == null) return;
      await widget.onSendMedia(file, type, null, null);
    } catch (e) {
      _toast('Gagal mengambil media: $e');
    }
  }

  void _showAttachSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      builder: (sheetContext) {
        Widget item(IconData icon, String label, String kind) {
          return InkWell(
            onTap: () {
              Navigator.pop(sheetContext);
              _pick(kind);
            },
            child: SizedBox(
              width: 80,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.primaryLight,
                    child: Icon(icon, color: AppColors.primaryDark),
                  ),
                  const SizedBox(height: 6),
                  Text(label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              alignment: WrapAlignment.spaceEvenly,
              runSpacing: 16,
              children: [
                item(Icons.photo_camera_rounded, 'Kamera', 'camera_photo'),
                item(Icons.videocam_rounded, 'Rekam video', 'camera_video'),
                item(Icons.photo_rounded, 'Foto galeri', 'gallery_photo'),
                item(Icons.video_library_rounded, 'Video galeri', 'gallery_video'),
              ],
            ),
          ),
        );
      },
    );
  }

  // -------------------------------------------------------------- STIKER

  void _showStickers() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.background,
      builder: (sheetContext) {
        return SafeArea(
          child: SizedBox(
            height: 260,
            child: GridView.count(
              crossAxisCount: 6,
              padding: const EdgeInsets.all(12),
              children: [
                for (final s in kStickers)
                  InkWell(
                    onTap: () {
                      Navigator.pop(sheetContext);
                      widget.onSendSticker(s);
                    },
                    child: Center(
                      child: Text(s, style: const TextStyle(fontSize: 32)),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ----------------------------------------------------------- VOICE NOTE

  Future<void> _startRecording() async {
    try {
      if (!await _recorder.hasPermission()) {
        _toast('Izin mikrofon ditolak. Aktifkan di pengaturan.');
        return;
      }
      var encoder = AudioEncoder.aacLc;
      var ext = 'm4a';
      var path = '';
      if (kIsWeb) {
        // Browser: pakai opus (webm) kalau didukung, kalau tidak wav
        if (await _recorder.isEncoderSupported(AudioEncoder.opus)) {
          encoder = AudioEncoder.opus;
          ext = 'webm';
        } else {
          encoder = AudioEncoder.wav;
          ext = 'wav';
        }
      } else {
        final dir = await getTemporaryDirectory();
        path = '${dir.path}/vn_${DateTime.now().millisecondsSinceEpoch}.m4a';
      }
      await _recorder.start(RecordConfig(encoder: encoder), path: path);
      _recordPath = path;
      _recordExt = ext;
      _seconds = 0;
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => _seconds++);
      });
      if (mounted) setState(() => _recording = true);
    } catch (e) {
      _toast('Gagal mulai merekam: $e');
    }
  }

  Future<void> _stopRecording({required bool send}) async {
    _timer?.cancel();
    final seconds = _seconds;
    final ext = _recordExt;
    String? path;
    try {
      path = await _recorder.stop();
    } catch (_) {
      path = _recordPath;
    }
    if (mounted) {
      setState(() {
        _recording = false;
        _seconds = 0;
      });
    }
    _recordPath = null;
    if (path == null || path.isEmpty) return;
    if (!send) return; // dibatalkan, file sementara dibiarkan (dibersihkan sistem)

    if (seconds < 1) {
      _toast('Rekaman terlalu pendek');
      return;
    }
    try {
      await widget.onSendMedia(XFile(path), MessageType.audio, seconds * 1000, ext);
    } catch (e) {
      _toast('Gagal mengirim pesan suara: $e');
    }
  }

  // ---------------------------------------------------------------- UI

  Widget _replyBar() {
    final r = widget.replyTo!;
    final who = r.senderId == widget.myUid
        ? 'Kamu'
        : (r.senderName.isEmpty ? 'Pesan' : r.senderName);
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(
        children: [
          Container(width: 3, height: 34, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Membalas $who',
                    style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w600,
                        fontSize: 12)),
                Text(r.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, color: AppColors.textSecondary)),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 20),
            onPressed: widget.onCancelReply,
          ),
        ],
      ),
    );
  }

  Widget _recordingRow() {
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
          onPressed: () => _stopRecording(send: false),
        ),
        const Icon(Icons.fiber_manual_record_rounded,
            color: AppColors.error, size: 14),
        const SizedBox(width: 6),
        Text(
          formatDuration(Duration(seconds: _seconds)),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: 12),
            child: Text('Merekam...',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
        ),
        CircleAvatar(
          backgroundColor: AppColors.primary,
          child: IconButton(
            icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
            onPressed: () => _stopRecording(send: true),
          ),
        ),
      ],
    );
  }

  Widget _inputRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        IconButton(
          icon: const Icon(Icons.add_circle_outline_rounded,
              color: AppColors.primaryDark),
          onPressed: _showAttachSheet,
        ),
        Expanded(
          child: TextField(
            controller: _ctrl,
            minLines: 1,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Ketik pesan',
              isDense: true,
              suffixIcon: IconButton(
                icon: const Icon(Icons.emoji_emotions_outlined,
                    color: AppColors.textSecondary),
                onPressed: _showStickers,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        CircleAvatar(
          backgroundColor: AppColors.primary,
          child: IconButton(
            icon: Icon(
              _hasText ? Icons.send_rounded : Icons.mic_rounded,
              color: Colors.white,
              size: 22,
            ),
            onPressed: _hasText ? _sendText : _startRecording,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.replyTo != null && !_recording) _replyBar(),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 8, 6),
              child: _recording ? _recordingRow() : _inputRow(),
            ),
          ],
        ),
      ),
    );
  }
}

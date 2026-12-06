import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Layar penuh untuk melihat foto atau memutar video.
class MediaViewerScreen extends StatefulWidget {
  final String url;
  final bool isVideo;

  const MediaViewerScreen({super.key, required this.url, required this.isVideo});

  @override
  State<MediaViewerScreen> createState() => _MediaViewerScreenState();
}

class _MediaViewerScreenState extends State<MediaViewerScreen> {
  VideoPlayerController? _controller;
  bool _videoError = false;

  @override
  void initState() {
    super.initState();
    if (widget.isVideo) _initVideo();
  }

  Future<void> _initVideo() async {
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _controller = c;
    try {
      await c.initialize();
      if (!mounted) return;
      c.addListener(() {
        if (mounted) setState(() {});
      });
      setState(() {});
      await c.play();
    } catch (_) {
      if (mounted) setState(() => _videoError = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Widget _buildVideo() {
    final c = _controller;
    if (_videoError) {
      return const Center(
        child: Text('Video tidak bisa diputar',
            style: TextStyle(color: Colors.white)),
      );
    }
    if (c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: c.value.aspectRatio,
              child: GestureDetector(
                onTap: () => c.value.isPlaying ? c.pause() : c.play(),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    VideoPlayer(c),
                    if (!c.value.isPlaying)
                      const Icon(Icons.play_circle_fill_rounded,
                          size: 72, color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        ),
        VideoProgressIndicator(c, allowScrubbing: true),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SafeArea(
        child: widget.isVideo
            ? _buildVideo()
            : Center(
                child: InteractiveViewer(
                  child: CachedNetworkImage(
                    imageUrl: widget.url,
                    fit: BoxFit.contain,
                    placeholder: (context, url) =>
                        const CircularProgressIndicator(),
                    errorWidget: (context, url, error) => const Icon(
                        Icons.broken_image_rounded,
                        color: Colors.white,
                        size: 64),
                  ),
                ),
              ),
      ),
    );
  }
}

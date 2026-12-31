import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Lightweight inline video/audio preview using platform video_player (no libmpv bloat).
class VideoPreviewDialog extends StatefulWidget {
  const VideoPreviewDialog({
    required this.title,
    required this.filePath,
    required this.onOpenExternal,
    super.key,
  });

  final String title;
  final String filePath;
  final VoidCallback onOpenExternal;

  @override
  State<VideoPreviewDialog> createState() => _VideoPreviewDialogState();
}

class _VideoPreviewDialogState extends State<VideoPreviewDialog> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final ctrl = VideoPlayerController.file(File(widget.filePath));
      _controller = ctrl;
      await ctrl.initialize();
      await ctrl.play();
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Inline preview unavailable on this device. Use Open in Player.');
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    return AlertDialog(
      title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      content: SizedBox(
        width: 360,
        child: _error != null
            ? Text(_error!)
            : (ctrl != null && ctrl.value.isInitialized)
                ? AspectRatio(
                    aspectRatio: ctrl.value.aspectRatio,
                    child: VideoPlayer(ctrl),
                  )
                : const SizedBox(
                    height: 160,
                    child: Center(child: CircularProgressIndicator()),
                  ),
      ),
      actions: <Widget>[
        if (ctrl != null && ctrl.value.isInitialized)
          IconButton(
            onPressed: () {
              setState(() {
                ctrl.value.isPlaying ? ctrl.pause() : ctrl.play();
              });
            },
            icon: Icon(ctrl.value.isPlaying ? Icons.pause : Icons.play_arrow),
          ),
        TextButton(onPressed: widget.onOpenExternal, child: const Text('Open External')),
        FilledButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
      ],
    );
  }
}

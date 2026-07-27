import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:rendering_engine/rendering_engine.dart';
import 'package:video_player/video_player.dart';
import 'dart:io';
import '../models/render_payload.dart';

class ProjectorWindow extends StatefulWidget {
  final String displayType;

  const ProjectorWindow({
    super.key,
    required this.displayType,
  });

  @override
  State<ProjectorWindow> createState() => _ProjectorWindowState();
}

class _ProjectorWindowState extends State<ProjectorWindow> {
  RenderPayload _currentPayload = RenderPayload(contentText: '', fontName: 'Roboto', isBlack: false);
  VideoPlayerController? _videoController;
  String? _activeMediaPath;

  @override
  void initState() {
    super.initState();
    DesktopMultiWindow.setMethodHandler(_handleProjectorMethodCall);
    // Request state specific to this display type (e.g., 'audience' or 'stage')
    DesktopMultiWindow.invokeMethod(0, 'request_initial_state', widget.displayType);
  }

  Future<dynamic> _handleProjectorMethodCall(MethodCall call, int fromWindowId) async {
    if (call.method == 'update_frame') {
      final payload = RenderPayload.fromJson(call.arguments as String);
      _updatePayload(payload);
    }
  }

  void _updatePayload(RenderPayload newPayload) {
    if (newPayload.mediaPath != _activeMediaPath) {
      _activeMediaPath = newPayload.mediaPath;
      _videoController?.dispose();
      _videoController = null;

      if (_activeMediaPath != null) {
        final lower = _activeMediaPath!.toLowerCase();
        if (lower.endsWith('.mp4') || lower.endsWith('.m4v') || lower.endsWith('.mov')) {
          final controller = VideoPlayerController.file(File(_activeMediaPath!));
          _videoController = controller;

          controller.initialize().then((_) {
            if (mounted && _videoController == controller) {
              controller.setLooping(true);
              controller.play();
              setState(() {});
            }
          }).catchError((_) {});
        }
      }
    }

    if (mounted) {
      setState(() => _currentPayload = newPayload);
    }
  }

  @override
  void dispose() {
    DesktopMultiWindow.setMethodHandler(null);
    _videoController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_currentPayload.isBlack) {
      return const Scaffold(backgroundColor: Colors.black);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SlideRenderer(
        contentText: _currentPayload.contentText,
        mediaPath: _currentPayload.mediaPath,
        videoController: _videoController,
        fontName: _currentPayload.fontName,
        isCompact: false,
      ),
    );
  }
}
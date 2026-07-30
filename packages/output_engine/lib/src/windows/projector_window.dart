import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:rendering_engine/rendering_engine.dart';
import 'package:video_player/video_player.dart';
import '../models/render_payload.dart';

class ProjectorWindow extends StatefulWidget {
  final String displayType;
  final int? displayId;

  const ProjectorWindow({
    super.key,
    required this.displayType,
    this.displayId,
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

    if (widget.displayId != null) {
      const MethodChannel('lefi_native_router').invokeMethod('snapToScreen', {
        'displayId': widget.displayId,
      });
    }

    DesktopMultiWindow.invokeMethod(0, 'request_initial_state', widget.displayType);
  }

  Future<dynamic> _handleProjectorMethodCall(MethodCall call, int fromWindowId) async {
    if (call.method == 'update_frame') {
      final payload = RenderPayload.fromJson(call.arguments as String);
      _updatePayload(payload);
    }
  }

  void _updatePayload(RenderPayload newPayload) {
    // 🚨 TRACE 2: Print incoming payload on the Projector Window
    print('🎯 [PROJECTOR WINDOW TRACE] Received Payload. Length: ${newPayload.contentText.length} chars');
    print('🎯 [PROJECTOR WINDOW TRACE] Target Text: "${newPayload.contentText}"');

    if (newPayload.mediaPath != _activeMediaPath) {
      _activeMediaPath = newPayload.mediaPath;

      if (_videoController != null) {
        final oldController = _videoController!;
        oldController.pause().then((_) => oldController.dispose());
        _videoController = null;
      }

      if (_activeMediaPath != null) {
        try {
          final controller = VideoPlayerController.file(File(_activeMediaPath!));
          _videoController = controller;

          controller.initialize().then((_) {
            if (mounted && _videoController == controller) {
              controller.setLooping(true);
              controller.play();
              setState(() {});
            }
          });
        } catch (_) {}
      }
    } else {
      try {
        _videoController?.play();
      } catch (_) {}
    }

    if (mounted) {
      setState(() => _currentPayload = newPayload);
      PlatformDispatcher.instance.scheduleFrame();
    }
  }

  // void _updatePayload(RenderPayload newPayload) {
  //   if (newPayload.mediaPath != _activeMediaPath) {
  //     _activeMediaPath = newPayload.mediaPath;
  //
  //     // FIX: Explicitly pause the native player before disposal to prevent memory leaks and log floods
  //     if (_videoController != null) {
  //       final oldController = _videoController!;
  //       oldController.pause().then((_) => oldController.dispose());
  //       _videoController = null;
  //     }
  //
  //     if (_activeMediaPath != null) {
  //       try {
  //         final controller = VideoPlayerController.file(File(_activeMediaPath!));
  //         _videoController = controller;
  //
  //         controller.initialize().then((_) {
  //           if (mounted && _videoController == controller) {
  //             controller.setLooping(true);
  //             controller.play();
  //             setState(() {});
  //           }
  //         });
  //       } catch (_) {}
  //     }
  //   } else {
  //     try {
  //       _videoController?.play();
  //     } catch (_) {}
  //   }
  //
  //   if (mounted) {
  //     setState(() => _currentPayload = newPayload);
  //     PlatformDispatcher.instance.scheduleFrame();
  //   }
  // }

  @override
  void dispose() {
    DesktopMultiWindow.setMethodHandler(null);
    // FIX: Halt playback on window close
    _videoController?.pause().then((_) => _videoController?.dispose());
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
        fontSize: _currentPayload.fontSize,
        fontColorValue: _currentPayload.fontColorValue,
        shadowIntensity: _currentPayload.shadowIntensity,
      ),
    );
  }
}
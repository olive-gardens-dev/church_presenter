import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class MediaCompositor extends StatelessWidget {
  final String? mediaPath;
  final VideoPlayerController? videoController;

  const MediaCompositor({
    super.key,
    this.mediaPath,
    this.videoController,
  });

  @override
  Widget build(BuildContext context) {
    // 🚨 BUG FIX: Check for the local video controller FIRST before aborting.
    // This allows the Command Center preview to play perfectly even if the physical mediaPath is null.
    if (mediaPath == null && videoController == null) {
      return Container(color: Colors.black);
    }

    bool isVideo = false;

    if (videoController != null) {
      isVideo = true;
    } else if (mediaPath != null) {
      final lower = mediaPath!.toLowerCase();
      isVideo = lower.endsWith('.mp4') || lower.endsWith('.m4v') || lower.endsWith('.mov');
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: Colors.black),

        // 🚨 BUG FIX: If we have an initialized controller, always prioritize it.
        if (isVideo && videoController != null && videoController!.value.isInitialized)
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: videoController!.value.size.width,
              height: videoController!.value.size.height,
              child: VideoPlayer(videoController!),
            ),
          )
        else if (!isVideo && mediaPath != null)
          Image.file(
            File(mediaPath!),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image, color: Colors.white24)),
          ),

        Container(color: Colors.black.withOpacity(0)),
      ],
    );
  }
}
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:remote_protocol/remote_protocol.dart';
import '../services/remote_client_service.dart';

class MediaBrowserScreen extends ConsumerStatefulWidget {
  const MediaBrowserScreen({super.key});

  @override
  ConsumerState<MediaBrowserScreen> createState() => _MediaBrowserScreenState();
}

class _MediaBrowserScreenState extends ConsumerState<MediaBrowserScreen> {
  List<dynamic> _mediaAssets = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchMedia();
  }

  void _fetchMedia() async {
    try {
      final cmd = FetchMediaCommand(
        protocolVersion: 1,
        messageId: 'cmd_${DateTime.now().millisecondsSinceEpoch}',
        timestamp: DateTime.now(),
      );

      final response = await ref.read(remoteClientProvider.notifier).sendRequest(cmd);

      if (mounted) {
        setState(() {
          _mediaAssets = response['results'] ?? [];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Media & Backgrounds', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        actions: [
          IconButton(
            icon: const Icon(Icons.stop_circle_outlined, color: Colors.redAccent),
            onPressed: () {
              ref.read(remoteClientProvider.notifier).stopMedia();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Media Stopped')));
            },
            tooltip: "Stop Current Media",
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white54),
            onPressed: () {
              setState(() => _isLoading = true);
              _fetchMedia();
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _mediaAssets.isEmpty
          ? const Center(child: Text("No media assets found on Presenter.", style: TextStyle(color: Colors.white54)))
          : GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.0,
        ),
        itemCount: _mediaAssets.length,
        itemBuilder: (context, index) {
          final asset = _mediaAssets[index];
          final name = asset['name'] ?? 'Unknown';
          final path = asset['path'] ?? '';
          final isVideo = asset['isVideo'] == true;

          return GestureDetector(
            onTap: () {
              ref.read(remoteClientProvider.notifier).playMedia(path);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Playing $name')));
            },
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E1E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white10),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isVideo ? Icons.movie_creation_rounded : Icons.image_rounded,
                    size: 48,
                    color: isVideo ? Colors.blueAccent : Colors.orangeAccent,
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Icon(Icons.play_circle_fill, color: Colors.white54, size: 24),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
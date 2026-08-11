import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:remote_protocol/remote_protocol.dart';
import '../services/remote_client_service.dart';

class SongsBrowserScreen extends ConsumerStatefulWidget {
  const SongsBrowserScreen({super.key});

  @override
  ConsumerState<SongsBrowserScreen> createState() => _SongsBrowserScreenState();
}

class _SongsBrowserScreenState extends ConsumerState<SongsBrowserScreen> {
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _searchResults = [];
  bool _isLoading = false;
  String _errorMessage = '';

  void _performSearch() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final cmd = SearchSongCommand(
        protocolVersion: 1,
        messageId: 'cmd_${DateTime.now().millisecondsSinceEpoch}',
        timestamp: DateTime.now(),
        query: query,
      );

      final response = await ref.read(remoteClientProvider.notifier).sendRequest(cmd);

      setState(() {
        _searchResults = response['results'] ?? [];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Songs Browser', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: CupertinoSearchTextField(
              controller: _searchController,
              placeholder: 'Search "Good Grace" or lyrics...',
              style: const TextStyle(color: Colors.white),
              onSubmitted: (_) => _performSearch(),
            ),
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage.isNotEmpty) {
      return Center(
        child: Text(_errorMessage, style: const TextStyle(color: Colors.redAccent)),
      );
    }

    if (_searchResults.isEmpty) {
      return const Center(
        child: Text("Search for a song to send to the live screens.", style: TextStyle(color: Colors.white54)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _searchResults.length,
      separatorBuilder: (_, __) => const Divider(color: Colors.white10),
      itemBuilder: (context, index) {
        final song = _searchResults[index];
        final title = song['title'] ?? 'Unknown Song';
        final preview = song['preview'] ?? '';
        final songId = song['id'];

        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          subtitle: Text(
            preview,
            style: const TextStyle(color: Colors.white70),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF007AFF),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              ref.read(remoteClientProvider.notifier).presentSong(songId);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sent $title to projector!')));
            },
            child: const Text('Present'),
          ),
        );
      },
    );
  }
}
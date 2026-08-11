import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:remote_protocol/remote_protocol.dart';
import '../services/remote_client_service.dart';

class BibleBrowserScreen extends ConsumerStatefulWidget {
  const BibleBrowserScreen({super.key});

  @override
  ConsumerState<BibleBrowserScreen> createState() => _BibleBrowserScreenState();
}

class _BibleBrowserScreenState extends ConsumerState<BibleBrowserScreen> {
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
      final cmd = SearchBibleCommand(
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
        title: const Text('Bible Browser', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: CupertinoSearchTextField(
              controller: _searchController,
              placeholder: 'Search "psa 11 2" or "Grace"',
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
        child: Text("Search for a scripture to display on the screens.", style: TextStyle(color: Colors.white54)),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _searchResults.length,
      separatorBuilder: (_, __) => const Divider(color: Colors.white10),
      itemBuilder: (context, index) {
        final verse = _searchResults[index];
        final reference = verse['reference'] ?? 'Unknown';
        final text = verse['text'] ?? '';

        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(reference, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          subtitle: Text(
            text,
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
              ref.read(remoteClientProvider.notifier).presentBibleVerse(
                'ENG_KJV', // It doesn't matter; the Mac will override with the active translation anyway!
                verse['bookNum'],
                verse['chapterNum'],
                verse['verseNum'],
              );
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sent $reference to projector!')));
            },
            child: const Text('Present'),
          ),
        );
      },
    );
  }
}
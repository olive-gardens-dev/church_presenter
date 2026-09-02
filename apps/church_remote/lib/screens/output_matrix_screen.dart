import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:remote_protocol/remote_protocol.dart';
import '../services/remote_client_service.dart';

class OutputMatrixScreen extends ConsumerStatefulWidget {
  const OutputMatrixScreen({super.key});

  @override
  ConsumerState<OutputMatrixScreen> createState() => _OutputMatrixScreenState();
}

class _OutputMatrixScreenState extends ConsumerState<OutputMatrixScreen> {
  bool _audienceOn = true;
  bool _stageOn = true;
  bool _musiciansOn = true;

  bool _obsStreaming = false;
  bool _obsRecording = false;

  List<dynamic> _obsScenes = [];
  bool _isLoadingScenes = true;

  @override
  void initState() {
    super.initState();
    _fetchObsScenes();
  }

  void _fetchObsScenes() async {
    try {
      final cmd = FetchObsScenesCommand(
          protocolVersion: 1,
          messageId: 'cmd_${DateTime.now().millisecondsSinceEpoch}',
          timestamp: DateTime.now()
      );
      final response = await ref.read(remoteClientProvider.notifier).sendRequest(cmd);

      if (mounted) {
        setState(() {
          _obsScenes = response['results'] ?? [];
          _isLoadingScenes = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingScenes = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Output & OBS Matrix', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white54),
            onPressed: () {
              setState(() => _isLoadingScenes = true);
              _fetchObsScenes();
            },
          )
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildSectionHeader('PHYSICAL DISPLAYS'),
          _buildToggleTile(
            title: 'Audience Projectors',
            icon: Icons.monitor_rounded,
            value: _audienceOn,
            activeColor: Colors.blueAccent,
            onChanged: (val) {
              setState(() => _audienceOn = val);
              ref.read(remoteClientProvider.notifier).toggleOutput('audience', val);
            },
          ),
          _buildToggleTile(
            title: 'Stage Display (Confidence)',
            icon: Icons.tv_rounded,
            value: _stageOn,
            activeColor: Colors.blueAccent,
            onChanged: (val) {
              setState(() => _stageOn = val);
              ref.read(remoteClientProvider.notifier).toggleOutput('stage', val);
            },
          ),
          _buildToggleTile(
            title: 'Musicians Foldback',
            icon: Icons.speaker_group_rounded,
            value: _musiciansOn,
            activeColor: Colors.blueAccent,
            onChanged: (val) {
              setState(() => _musiciansOn = val);
              ref.read(remoteClientProvider.notifier).toggleOutput('musicians', val);
            },
          ),

          const SizedBox(height: 32),
          _buildSectionHeader('OBS STUDIO INTEGRATION'),

          _buildToggleTile(
            title: 'OBS Livestream (YouTube/FB)',
            icon: Icons.cell_tower_rounded,
            value: _obsStreaming,
            activeColor: Colors.redAccent,
            onChanged: (val) {
              setState(() => _obsStreaming = val);
              ref.read(remoteClientProvider.notifier).triggerObsAction(val ? 'startStream' : 'stopStream');
            },
          ),
          _buildToggleTile(
            title: 'OBS Local Recording',
            icon: Icons.radio_button_checked,
            value: _obsRecording,
            activeColor: Colors.redAccent,
            onChanged: (val) {
              setState(() => _obsRecording = val);
              ref.read(remoteClientProvider.notifier).triggerObsAction(val ? 'startRecord' : 'stopRecord');
            },
          ),

          const SizedBox(height: 32),
          _buildSectionHeader('OBS SCENE SELECTION'),
          _buildSceneSelector(),
        ],
      ),
    );
  }

  Widget _buildSceneSelector() {
    if (_isLoadingScenes) {
      return const Padding(
        padding: EdgeInsets.all(16.0),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_obsScenes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16.0),
        child: Text("No OBS scenes found. Ensure OBS WebSocket is active on the Presenter Mac.", style: TextStyle(color: Colors.white54)),
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: _obsScenes.map((scene) {
        final sceneName = scene['name'] ?? 'Unknown';
        return ActionChip(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          backgroundColor: const Color(0xFF1E1E1E),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: const BorderSide(color: Colors.white10),
          ),
          label: Text(sceneName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          avatar: const Icon(Icons.videocam_rounded, color: Colors.white54, size: 18),
          onPressed: () {
            ref.read(remoteClientProvider.notifier).changeObsScene(sceneName);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Camera switched to $sceneName')));
          },
        );
      }).toList(),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 4),
      child: Text(
        title,
        style: const TextStyle(
          color: Colors.white54,
          fontSize: 12,
          fontWeight: FontWeight.bold,
          letterSpacing: 2.0,
        ),
      ),
    );
  }

  Widget _buildToggleTile({
    required String title,
    required IconData icon,
    required bool value,
    required Color activeColor,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: value ? activeColor.withOpacity(0.5) : Colors.white10),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(icon, color: value ? activeColor : Colors.white54, size: 28),
        title: Text(title, style: TextStyle(color: Colors.white, fontWeight: value ? FontWeight.bold : FontWeight.normal)),
        trailing: CupertinoSwitch(
          value: value,
          activeColor: activeColor,
          onChanged: onChanged,
        ),
      ),
    );
  }
}
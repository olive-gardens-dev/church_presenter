import 'package:flutter/material.dart';
import 'package:lumen_design/lumen_design.dart'; // Using your design system tokens

class CommandCenterPanel extends StatefulWidget {
  const CommandCenterPanel({super.key});

  @override
  State<CommandCenterPanel> createState() => _CommandCenterPanelState();
}

class _CommandCenterPanelState extends State<CommandCenterPanel> {
  int _activeTabIndex = 5; // Defaulting to the History tab [T]

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 400, // Fixed width for the right panel
      decoration: const BoxDecoration(
        color: LumenColors.surfaceDark,
        border: Border(left: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Column(
        children: [
          _buildSection1GlobalHeader(),
          _buildSection2And3PreviewAndLayers(),
          _buildSection4TransportControls(),
          _buildSection5Palettes(),
          _buildSection6ActivePalette(),
          _buildSection7Footer(),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION 1: The Global Header
  // ==========================================
  Widget _buildSection1GlobalHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Left: Audience and Stage Status
          Row(
            children: [
              _buildStatusDot('Audience', LumenColors.danger), // Offline
              const SizedBox(width: 16),
              _buildStatusDot('Stage', LumenColors.success),  // Online
            ],
          ),
          // Right: Notifications and Status
          Row(
            children: [
              const Icon(Icons.notifications_none_rounded, color: Colors.white70, size: 20),
              const SizedBox(width: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: LumenColors.accentAmber,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('1', style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatusDot(String label, Color color) {
    return Column(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ],
    );
  }

  // ==========================================
  // SECTIONS 2 & 3: Preview Monitor & Clear Stack
  // ==========================================
  Widget _buildSection2And3PreviewAndLayers() {
    return Padding(
      padding: const EdgeInsets.all(12.0),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white24, width: 1),
          ),
          child: Stack(
            children: [
              // Audio Meters (Left Edge)
              Positioned(
                left: 8,
                bottom: 8,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _buildAudioMeter(0.6),
                    const SizedBox(width: 4),
                    _buildAudioMeter(0.7),
                  ],
                ),
              ),

              // Screen Dropdown (Bottom Left)
              Positioned(
                left: 32,
                bottom: 8,
                child: Row(
                  children: const [
                    Text('Screen 1', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    Icon(Icons.keyboard_arrow_down, color: Colors.white70, size: 14),
                  ],
                ),
              ),

              // SECTION 3: "Clear" Layer Stack (Right Edge)
              Positioned(
                right: 8,
                top: 8,
                bottom: 8,
                child: Container(
                  width: 40,
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildClearIcon(Icons.music_note_rounded), // Audio
                      _buildClearIcon(Icons.send_rounded),       // Messages
                      _buildClearIcon(Icons.layers_rounded),     // Props
                      _buildClearIcon(Icons.campaign_rounded),   // Announcements
                      _buildClearIcon(Icons.slideshow_rounded),  // Slide Content
                      _buildClearIcon(Icons.image_rounded),      // Background Media
                      _buildClearIcon(Icons.videocam_rounded),   // Video Input
                      // The Ultimate Panic Button
                      Container(
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: LumenColors.danger),
                        padding: const EdgeInsets.all(4),
                        child: const Icon(Icons.close_rounded, color: Colors.white, size: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAudioMeter(double fill) {
    return Container(
      width: 6,
      height: 60,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: const [LumenColors.success, LumenColors.warning, LumenColors.danger],
          stops: const [0.0, 0.7, 1.0],
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }

  Widget _buildClearIcon(IconData icon) {
    return Icon(icon, color: Colors.white70, size: 16);
  }

  // ==========================================
  // SECTION 4: Transport & Playback
  // ==========================================
  Widget _buildSection4TransportControls() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          // Scrubber Bar
          Container(
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
            alignment: Alignment.centerLeft,
            child: Container(
              width: 150, // Simulated progress
              decoration: BoxDecoration(
                color: LumenColors.accentBlue,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Controls
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.replay_10_rounded, color: Colors.white70, size: 24),
              const SizedBox(width: 16),
              const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 32),
              const SizedBox(width: 16),
              const Icon(Icons.forward_10_rounded, color: Colors.white70, size: 24),
              const SizedBox(width: 16),
              const Icon(Icons.skip_next_rounded, color: Colors.white70, size: 24),
              const Spacer(),
              const Icon(Icons.playlist_play_rounded, color: Colors.white70, size: 24),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION 5: Palettes / Tool Tabs
  // ==========================================
  Widget _buildSection5Palettes() {
    final icons = [
      Icons.music_note_rounded, // Audio
      Icons.animation_rounded,  // Transitions
      Icons.timer_rounded,      // Timers
      Icons.send_rounded,       // Messages
      Icons.layers_rounded,     // Props
      Icons.history_rounded,    // [T] History
    ];

    return Container(
      height: 40,
      decoration: const BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        border: Border.symmetric(horizontal: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        children: List.generate(icons.length, (index) {
          final isActive = _activeTabIndex == index;
          return Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _activeTabIndex = index),
              child: Container(
                color: isActive ? LumenColors.accentBlue : Colors.transparent,
                child: Icon(
                  icons[index],
                  color: isActive ? Colors.white : Colors.white54,
                  size: 20,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ==========================================
  // SECTION 6: The Active Palette
  // ==========================================
  Widget _buildSection6ActivePalette() {
    return Expanded(
      child: _activeTabIndex == 5
          ? _buildHistoryPalette() // Render History if [T] is selected
          : _buildAudioPalette(),  // Placeholder for others
    );
  }

  Widget _buildHistoryPalette() {
    // Dummy history ledger
    final historyLogs = [
      {'icon': Icons.menu_book_rounded, 'title': '1 John 1:4', 'time': '16:20:36'},
      {'icon': Icons.music_note_rounded, 'title': 'How Great Thou Art - Verse 2', 'time': '16:15:10'},
      {'icon': Icons.music_note_rounded, 'title': 'How Great Thou Art - Chorus', 'time': '16:14:45'},
      {'icon': Icons.slideshow_rounded, 'title': 'Welcome Loop', 'time': '15:50:00'},
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: LumenColors.surfaceElevatedDark,
          width: double.infinity,
          child: const Text('PRESENTATION HISTORY', style: TextStyle(color: Colors.white54, fontSize: 10, letterSpacing: 1.2)),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: historyLogs.length,
            separatorBuilder: (context, index) => const Divider(color: Colors.white10, height: 1),
            itemBuilder: (context, index) {
              final log = historyLogs[index];
              return ListTile(
                dense: true,
                leading: Icon(log['icon'] as IconData, color: LumenColors.accentBlue, size: 18),
                title: Text(log['title'] as String, style: const TextStyle(color: Colors.white, fontSize: 13)),
                trailing: Text(log['time'] as String, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                onTap: () {
                  // In the future, tapping this instantly refires the slide to the output
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAudioPalette() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.download_rounded, color: Colors.white54, size: 32),
          ),
          const SizedBox(height: 16),
          const Text('Import Media', style: TextStyle(color: Colors.white54)),
        ],
      ),
    );
  }

  // ==========================================
  // SECTION 7: The Footer
  // ==========================================
  Widget _buildSection7Footer() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        children: [
          const Icon(Icons.shuffle_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 12),
          const Icon(Icons.filter_list_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 8),
          const Expanded(
            child: Text('Filter...', style: TextStyle(color: Colors.white38, fontSize: 12)),
          ),
          const Icon(Icons.grid_view_rounded, color: Colors.white54, size: 16),
          const SizedBox(width: 8),
          SizedBox(
            width: 60,
            child: SliderTheme(
              data: SliderThemeData(
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                trackHeight: 2,
                activeTrackColor: LumenColors.accentBlue,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.white,
              ),
              child: Slider(value: 0.5, onChanged: (v) {}),
            ),
          ),
        ],
      ),
    );
  }
}
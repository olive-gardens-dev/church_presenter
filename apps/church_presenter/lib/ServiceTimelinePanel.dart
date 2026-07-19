import 'package:flutter/material.dart';
import 'package:lumen_design/lumen_design.dart';

class ServiceTimelinePanel extends StatefulWidget {
  const ServiceTimelinePanel({super.key});

  @override
  State<ServiceTimelinePanel> createState() => _ServiceTimelinePanelState();
}

class _ServiceTimelinePanelState extends State<ServiceTimelinePanel> {
  // Simulating active selection states
  String _activeLibraryItem = 'Sample Playlist';
  String _activeTimelineItem = 'Announcements';

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 280, // Fixed width for the left panel
      decoration: const BoxDecoration(
        color: LumenColors.surfaceDark,
        border: Border(right: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Column(
        children: [
          _buildGlobalActionHeader(),
          const Divider(color: Colors.white10, height: 1),
          // Block 1: Library & Playlist Hub (Takes 35% of remaining space)
          Expanded(
            flex: 35,
            child: _buildLibraryHub(),
          ),
          // Block 2: Run-of-Show Timeline (Takes 65% of remaining space)
          Expanded(
            flex: 65,
            child: _buildRunOfShowTimeline(),
          ),
          _buildFilterBar(),
        ],
      ),
    );
  }

  // ==========================================
  // 1. GLOBAL ACTION HEADER
  // ==========================================
  Widget _buildGlobalActionHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildActionIcon(Icons.search_rounded, 'Search'),
          _buildActionIcon(Icons.text_format_rounded, 'Text'),
          _buildActionIcon(Icons.palette_rounded, 'Theme'),
        ],
      ),
    );
  }

  Widget _buildActionIcon(IconData icon, String label) {
    return Column(
      children: [
        Icon(icon, color: Colors.white70, size: 22),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 10)),
      ],
    );
  }

  // ==========================================
  // 2. BLOCK 1: LIBRARY & PLAYLIST HUB
  // ==========================================
  Widget _buildLibraryHub() {
    return Container(
      color: LumenColors.backgroundDark, // Slightly darker to differentiate
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _buildSectionHeader('LIBRARY', trailingIcon: Icons.add),
          _buildLibraryItem(Icons.folder_rounded, 'Sample 1'),
          _buildLibraryItem(Icons.folder_rounded, 'Default'),

          const SizedBox(height: 8),

          _buildSectionHeader('PLAYLIST'),
          _buildLibraryItem(Icons.queue_music_rounded, 'Playlist'),
          _buildLibraryItem(Icons.queue_music_rounded, 'Sample Playlist'),
        ],
      ),
    );
  }

  Widget _buildLibraryItem(IconData icon, String title) {
    final isActive = _activeLibraryItem == title;
    return InkWell(
      onTap: () => setState(() => _activeLibraryItem = title),
      child: Container(
        color: isActive ? Colors.white.withOpacity(0.1) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 16, color: isActive ? LumenColors.accentBlue : Colors.white70),
            const SizedBox(width: 12),
            Text(
              title,
              style: TextStyle(
                color: isActive ? Colors.white : Colors.white70,
                fontSize: 13,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 3. BLOCK 2: RUN-OF-SHOW TIMELINE
  // ==========================================
  Widget _buildRunOfShowTimeline() {
    return Column(
      children: [
        // 11 ITEMS Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: LumenColors.surfaceElevatedDark,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('11 ITEMS', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)),
              Icon(Icons.add, color: Colors.white54, size: 16),
            ],
          ),
        ),

        // The Scrollable Timeline
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              _buildTimelineGroupHeader('PreShow', color: const Color(0xFF2E3D2A)), // Faded green tint
              _buildTimelineItem(Icons.amp_stories_rounded, 'Announcements', 'Sample 1'),
              _buildTimelineItem(Icons.timer_rounded, 'Countdown', 'Sample 1'),

              _buildTimelineGroupHeader('Music', color: const Color(0xFF2A3645)), // Faded blue tint
              _buildTimelineItem(Icons.music_note_rounded, 'Good Grace', 'Sample 1'),
              _buildTimelineItem(Icons.music_note_rounded, 'Way Maker', 'Sample 1'),
              _buildTimelineItem(Icons.music_note_rounded, 'Another In The Fire', 'Sample 1'),
              _buildTimelineItem(Icons.music_note_rounded, 'Nothing Else', 'Sample 1'),

              _buildTimelineGroupHeader('Presentation', color: const Color(0xFF45352A)), // Faded amber tint
              _buildTimelineItem(Icons.slideshow_rounded, 'Sample Presentation', ''),
              _buildTimelineItem(Icons.menu_book_rounded, 'John 1_1-3 (ASB)', 'Sample 1'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineGroupHeader(String title, {required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: color,
      child: Text(
        title,
        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildTimelineItem(IconData icon, String title, String libraryName) {
    final isActive = _activeTimelineItem == title;
    return InkWell(
      onTap: () => setState(() => _activeTimelineItem = title),
      child: Container(
        color: isActive ? LumenColors.accentBlue : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 16, color: isActive ? Colors.white : Colors.white54),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  color: isActive ? Colors.white : Colors.white70,
                  fontSize: 13,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (libraryName.isNotEmpty)
              Text(
                libraryName,
                style: TextStyle(
                  color: isActive ? Colors.white70 : Colors.white38,
                  fontSize: 11,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // SHARED UTILITIES
  // ==========================================
  Widget _buildSectionHeader(String title, {IconData? trailingIcon}) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
          if (trailingIcon != null)
            Row(
              children: [
                Icon(trailingIcon, color: Colors.white54, size: 14),
                const SizedBox(width: 8),
                const Icon(Icons.keyboard_arrow_up_rounded, color: Colors.white54, size: 16),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        border: Border(top: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        children: const [
          Icon(Icons.filter_list_rounded, color: Colors.white54, size: 18),
          SizedBox(width: 8),
          Text('Filter', style: TextStyle(color: Colors.white38, fontSize: 13)),
        ],
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:lumen_design/lumen_design.dart';

class PresentationWorkspaceScreen extends StatefulWidget {
  const PresentationWorkspaceScreen({super.key});

  @override
  State<PresentationWorkspaceScreen> createState() => _PresentationWorkspaceScreenState();
}

class _PresentationWorkspaceScreenState extends State<PresentationWorkspaceScreen> {
  int _activeSlideIndex = 0;
  String _selectedDirectory = 'Sermons';
  String _selectedPresentation = 'Romans 8 - Victorious Life';

  String _selectedTheme = 'Lumen Default';
  String _selectedTransition = 'Dissolve (0.5s)';

  // Mock directory structure
  final List<String> _directories = [
    'Announcements',
    'Sermons',
    'Special Events',
    'Guest Speakers',
    'Youth Ministry',
  ];

  // Mock presentations within the selected directory
  final List<Map<String, String>> _mockPresentations = [
    {'title': 'Romans 8 - Victorious Life', 'date': 'July 19, 2026', 'directory': 'Sermons'},
    {'title': 'The Beatitudes Part 1', 'date': 'July 12, 2026', 'directory': 'Sermons'},
    {'title': 'Vision Sunday Deck', 'date': 'Jan 04, 2026', 'directory': 'Sermons'},
    {'title': 'Pre-Service Announcements', 'date': 'Weekly', 'directory': 'Announcements'},
    {'title': 'VBS 2026 Intro', 'date': 'June 15, 2026', 'directory': 'Special Events'},
  ];

  // Mock themes and transitions
  final List<String> _themes = ['Lumen Default', 'Dark Minimal', 'Lower Thirds', 'Full Bleed Image'];
  final List<String> _transitions = ['Cut', 'Dissolve (0.5s)', 'Fade to Black', 'Slide Left'];

  // Mock slides for the active presentation
  final List<Map<String, dynamic>> _mockSlides = [
    {
      'type': 'Title',
      'title': 'ROMANS 8',
      'subtitle': 'The Victorious Christian Life',
      'hasMedia': true,
      'macro': 'Stage: Title Look'
    },
    {
      'type': 'Scripture',
      'title': 'Romans 8:1',
      'subtitle': 'There is therefore now no condemnation to them which are in Christ Jesus...',
      'hasMedia': false,
      'macro': ''
    },
    {
      'type': 'Bullet Points',
      'title': 'Three Pillars of Chapter 8',
      'subtitle': '1. Freedom from Judgment\n2. Power of the Spirit\n3. Unbreakable Love',
      'hasMedia': false,
      'macro': ''
    },
    {
      'type': 'Quote',
      'title': 'Charles Spurgeon',
      'subtitle': '"There is no condemnation, because there is no accusation..."',
      'hasMedia': false,
      'macro': ''
    },
    {
      'type': 'Scripture',
      'title': 'Romans 8:37',
      'subtitle': 'Nay, in all these things we are more than conquerors through him that loved us.',
      'hasMedia': false,
      'macro': 'Lighting: Blue'
    },
    {
      'type': 'Blank',
      'title': '',
      'subtitle': '',
      'hasMedia': true,
      'macro': 'Clear Text Layer'
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left: Presentation Directory Explorer
        _buildDirectoryExplorer(),

        // Right: Slide Grid Canvas
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildOmniHeader(),
                const SizedBox(height: 16),
                Expanded(
                  child: _buildGridCanvas(),
                ),
                _buildUtilityTray(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // 1. DIRECTORY EXPLORER (LEFT PANEL)
  // ==========================================
  Widget _buildDirectoryExplorer() {
    final filteredPresentations = _mockPresentations.where((p) => p['directory'] == _selectedDirectory).toList();

    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: LumenColors.backgroundDark,
        border: Border(right: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sleek Header & Filter
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PRESENTATION LIBRARY',
                  style: TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.search_rounded, color: Colors.white38, size: 14),
                      SizedBox(width: 8),
                      Text('Filter decks...', style: TextStyle(color: Colors.white38, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(color: Colors.white10, height: 1),

          // Directory Selection Row (Horizontal scroll for folders)
          SizedBox(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _directories.length,
              itemBuilder: (context, index) {
                final dir = _directories[index];
                final isSelected = dir == _selectedDirectory;

                return InkWell(
                  onTap: () => setState(() => _selectedDirectory = dir),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? LumenColors.accentBlue.withOpacity(0.15) : Colors.transparent,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: isSelected ? LumenColors.accentBlue : Colors.white10),
                    ),
                    child: Text(
                      dir,
                      style: TextStyle(
                        color: isSelected ? LumenColors.accentBlue : Colors.white54,
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(color: Colors.white10, height: 1),

          // Presentations List
          Expanded(
            child: filteredPresentations.isEmpty
                ? const Center(child: Text('No presentations found.', style: TextStyle(color: Colors.white38, fontSize: 12)))
                : ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: filteredPresentations.length,
              itemBuilder: (context, index) {
                final presentation = filteredPresentations[index];
                final isSelected = presentation['title'] == _selectedPresentation;

                return InkWell(
                  onTap: () => setState(() {
                    _selectedPresentation = presentation['title']!;
                    _activeSlideIndex = 0; // Reset active slide on deck change
                  }),
                  child: Container(
                    color: isSelected ? Colors.white.withOpacity(0.03) : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        const Icon(Icons.slideshow_rounded, color: Colors.white38, size: 16),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                presentation['title']!,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : Colors.white70,
                                  fontSize: 13,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                presentation['date']!,
                                style: const TextStyle(color: Colors.white38, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          const Icon(Icons.arrow_forward_ios_rounded, color: LumenColors.accentBlue, size: 14),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 2. OMNI-HEADER
  // ==========================================
  Widget _buildOmniHeader() {
    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white10),
      ),
      child: Row(
        children: [
          const Icon(Icons.slideshow_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 12),
          // Breadcrumbs
          RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 14, color: Colors.white70),
              children: [
                TextSpan(text: '$_selectedDirectory '),
                const TextSpan(text: '> ', style: TextStyle(color: Colors.white38)),
                TextSpan(text: _selectedPresentation, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ],
            ),
          ),

          const Spacer(),

          // Theme Selector
          _buildCustomDropdown(
            icon: Icons.palette_outlined,
            value: _selectedTheme,
            items: _themes,
            onChanged: (String? newValue) {
              if (newValue != null) setState(() => _selectedTheme = newValue);
            },
          ),
          const SizedBox(width: 16),

          // Transition Selector
          _buildCustomDropdown(
            icon: Icons.animation_rounded,
            value: _selectedTransition,
            items: _transitions,
            onChanged: (String? newValue) {
              if (newValue != null) setState(() => _selectedTransition = newValue);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildCustomDropdown({
    required IconData icon,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white10),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          dropdownColor: LumenColors.surfaceDark,
          icon: const Padding(
            padding: EdgeInsets.only(left: 8.0),
            child: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white54, size: 18),
          ),
          style: const TextStyle(
            color: LumenColors.accentBlue,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
          onChanged: onChanged,
          items: items.map<DropdownMenuItem<String>>((String item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Row(
                children: [
                  Icon(icon, color: Colors.white54, size: 14),
                  const SizedBox(width: 8),
                  Text(item, style: const TextStyle(color: Colors.white)),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // 3. SLIDE GRID CANVAS
  // ==========================================
  Widget _buildGridCanvas() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Row(
            children: [
              Text(
                _selectedPresentation,
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w300),
              ),
              const Spacer(),
              const Icon(Icons.grid_view_rounded, color: Colors.white38, size: 16),
              const SizedBox(width: 16),
              const Icon(Icons.linear_scale_rounded, color: Colors.white38, size: 16),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: 16 / 10,
            ),
            itemCount: _mockSlides.length,
            itemBuilder: (context, index) {
              return _buildSlideCard(index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSlideCard(int index) {
    final slide = _mockSlides[index];
    final isLive = index == _activeSlideIndex;

    return GestureDetector(
      onTap: () => setState(() => _activeSlideIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: isLive ? [
            BoxShadow(
              color: LumenColors.accentBlue.withOpacity(0.5),
              blurRadius: 12,
              spreadRadius: 2,
            )
          ] : [],
          border: Border.all(
            color: isLive ? LumenColors.accentBlue : Colors.white10,
            width: isLive ? 3 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            children: [
              // Presentation Background
              Container(
                decoration: BoxDecoration(
                  gradient: slide['hasMedia']
                      ? const LinearGradient(
                    colors: [Color(0xFF0F2027), Color(0xFF2C5364)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                      : null,
                  color: slide['hasMedia'] ? null : Colors.black45,
                ),
              ),

              // Checkerboard Overlay for Transparency
              if (!slide['hasMedia'])
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.02,
                    child: GridPaper(
                      color: Colors.white,
                      divisions: 1,
                      subdivisions: 1,
                      interval: 20,
                    ),
                  ),
                ),

              // Slide Content
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (slide['title'].toString().isNotEmpty)
                        Text(
                          slide['title'] as String,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: slide['type'] == 'Title' ? LumenColors.accentAmber : Colors.white,
                            fontSize: slide['type'] == 'Title' ? 16 : 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      if (slide['subtitle'].toString().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          slide['subtitle'] as String,
                          textAlign: TextAlign.center,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10,
                            height: 1.4,
                          ),
                        ),
                      ]
                    ],
                  ),
                ),
              ),

              // Macro/Action Icons (Top Right)
              if (slide['macro'].toString().isNotEmpty)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Tooltip(
                    message: slide['macro'] as String,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(Icons.layers_rounded, color: LumenColors.accentAmber, size: 12),
                    ),
                  ),
                ),

              // Slide Type/Index Indicator (Bottom Band)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  color: LumenColors.accentBlue.withOpacity(0.85),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${index + 1}  ${slide['type']}',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                      if (isLive)
                        const Icon(Icons.sensors_rounded, color: Colors.white, size: 11),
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

  // ==========================================
  // 4. BOTTOM UTILITY TRAY
  // ==========================================
  Widget _buildUtilityTray() {
    return Container(
      height: 48,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        borderRadius: BorderRadius.all(Radius.circular(8)),
        border: Border(top: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Row(
        children: [
          // Slide Actions
          Tooltip(
            message: 'Add New Slide',
            child: InkWell(
              onTap: () {},
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(8.0),
                child: Icon(Icons.add_to_photos_rounded, color: Colors.white70, size: 20),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Edit Presentation',
            child: InkWell(
              onTap: () {},
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(8.0),
                child: Icon(Icons.edit_document, color: Colors.white54, size: 20),
              ),
            ),
          ),

          const Spacer(),

          // Layout Scaling Toggles
          const Icon(Icons.grid_view_rounded, color: Colors.white54, size: 16),
          const SizedBox(width: 12),
          const Icon(Icons.format_list_bulleted_rounded, color: Colors.white38, size: 16),
          const SizedBox(width: 12),
          SizedBox(
            width: 80,
            child: SliderTheme(
              data: SliderThemeData(
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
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
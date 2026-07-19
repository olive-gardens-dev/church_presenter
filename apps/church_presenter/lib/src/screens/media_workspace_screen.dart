import 'package:flutter/material.dart';
import 'package:lumen_design/lumen_design.dart';

class MediaWorkspaceScreen extends StatefulWidget {
  const MediaWorkspaceScreen({super.key});

  @override
  State<MediaWorkspaceScreen> createState() => _MediaWorkspaceScreenState();
}

class _MediaWorkspaceScreenState extends State<MediaWorkspaceScreen> {
  int _activeAssetIndex = 0;
  String _selectedSource = 'Sample Content';
  String _activeFilter = 'All Media';

  final List<String> _cloudSources = [
    'Motion Graphics',
    'Cinematic',
    'Free',
    'The Chosen',
  ];

  final List<String> _localSources = [
    'Playlists',
    'Sample Content',
    'Video Inputs',
  ];

  final List<String> _mediaFilters = [
    'All Media',
    'Videos Only',
    'Images Only',
    'Live Inputs',
  ];

  final List<Map<String, dynamic>> _mockMediaAssets = [
    {'title': 'Shadow Flow 01', 'duration': '0:45.03', 'isLooping': true},
    {'title': 'Shadow Flow 02', 'duration': '0:45.03', 'isLooping': true},
    {'title': 'Abstract Glass 01', 'duration': '1:20.00', 'isLooping': true},
    {'title': 'Countdown 5 Min', 'duration': '5:00.00', 'isLooping': false},
    {'title': 'Welcome Loop', 'duration': '0:30.00', 'isLooping': true},
    {'title': 'Closing Slide', 'duration': '--:--', 'isLooping': false},
    {'title': 'Baptism Graphic', 'duration': '--:--', 'isLooping': false},
    {'title': 'Ambient Particles', 'duration': '2:15.10', 'isLooping': true},
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left: Source Explorer
        _buildSourceExplorer(),

        // Right: Media Canvas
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
  // 1. SOURCE EXPLORER (LEFT PANEL)
  // ==========================================
  Widget _buildSourceExplorer() {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: LumenColors.backgroundDark,
        border: Border(right: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cloud Subscription Search
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Container(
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
                  Text('Search ProContent...', style: TextStyle(color: Colors.white38, fontSize: 13)),
                ],
              ),
            ),
          ),

          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildDirectorySection('CLOUD ASSETS', _cloudSources, Icons.cloud_outlined),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                  child: Divider(color: Colors.white10, height: 1),
                ),
                _buildDirectorySection('LOCAL DIRECTORIES', _localSources, Icons.folder_outlined),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDirectorySection(String header, List<String> items, IconData iconType) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            header,
            style: const TextStyle(
                color: Colors.white38,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.5
            ),
          ),
        ),
        ...items.map((item) {
          final isSelected = item == _selectedSource;
          // Assign specific icon to Live Inputs
          final itemIcon = item == 'Video Inputs' ? Icons.videocam_outlined : iconType;

          return InkWell(
            onTap: () => setState(() => _selectedSource = item),
            child: Container(
              color: isSelected ? Colors.white.withOpacity(0.03) : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(itemIcon, color: isSelected ? LumenColors.accentBlue : Colors.white54, size: 16),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white70,
                        fontSize: 13,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (isSelected)
                    const Icon(Icons.arrow_forward_ios_rounded, color: LumenColors.accentBlue, size: 14),
                ],
              ),
            ),
          );
        }).toList(),
      ],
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
          const Icon(Icons.dns_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 12),
          // Breadcrumbs
          RichText(
            text: TextSpan(
              style: const TextStyle(fontSize: 14, color: Colors.white70),
              children: [
                const TextSpan(text: 'Local '),
                const TextSpan(text: '> ', style: TextStyle(color: Colors.white38)),
                TextSpan(text: _selectedSource, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              ],
            ),
          ),

          const Spacer(),

          // Media Type Filter
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white10),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _activeFilter,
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
                onChanged: (String? newValue) {
                  if (newValue != null) setState(() => _activeFilter = newValue);
                },
                items: _mediaFilters.map<DropdownMenuItem<String>>((String item) {
                  return DropdownMenuItem<String>(
                    value: item,
                    child: Text(item, style: const TextStyle(color: Colors.white)),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 3. GRID CANVAS
  // ==========================================
  Widget _buildGridCanvas() {
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        crossAxisSpacing: 16,
        mainAxisSpacing: 24, // Extra space for title text below card
        childAspectRatio: 16 / 11, // Accommodates thumbnail + text underneath
      ),
      itemCount: _mockMediaAssets.length,
      itemBuilder: (context, index) {
        return _buildMediaCard(index);
      },
    );
  }

  Widget _buildMediaCard(int index) {
    final asset = _mockMediaAssets[index];
    final isLive = index == _activeAssetIndex;

    return GestureDetector(
      onTap: () => setState(() => _activeAssetIndex = index),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 16:9 Asset Thumbnail Container
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                boxShadow: isLive ? [
                  BoxShadow(
                    color: LumenColors.accentAmber.withOpacity(0.4),
                    blurRadius: 10,
                    spreadRadius: 1,
                  )
                ] : [],
                border: Border.all(
                  color: isLive ? LumenColors.accentAmber : Colors.white10,
                  width: isLive ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: Stack(
                  children: [
                    // Media Placeholder Background
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF232526), Color(0xFF414345)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),

                    // Hardware Input / Placeholder Icon
                    Center(
                      child: Icon(
                        asset['isLooping'] ? Icons.motion_photos_on_rounded : Icons.image_rounded,
                        color: Colors.white24,
                        size: 32,
                      ),
                    ),

                    // Overlay Data Band
                    Positioned(
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.black.withOpacity(0.8), Colors.transparent],
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              asset['duration'] as String,
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            Icon(
                              asset['isLooping'] ? Icons.loop_rounded : Icons.stop_rounded,
                              color: Colors.white70,
                              size: 14,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),

          // Asset Title
          Text(
            '${index + 1}  ${asset['title']}',
            style: TextStyle(
              color: isLive ? Colors.white : Colors.white70,
              fontSize: 12,
              fontWeight: isLive ? FontWeight.w600 : FontWeight.normal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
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
          // Import & Transport Actions
          const Icon(Icons.add_rounded, color: Colors.white70, size: 20),
          const SizedBox(width: 16),
          Container(width: 1, height: 20, color: Colors.white24),
          const SizedBox(width: 16),
          const Icon(Icons.pause_rounded, color: Colors.white54, size: 20),
          const SizedBox(width: 12),
          const Icon(Icons.skip_next_rounded, color: Colors.white54, size: 20),

          const Spacer(),

          // Local Filter Search
          Container(
            width: 180,
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white10),
            ),
            child: Row(
              children: const [
                Icon(Icons.filter_list_rounded, color: Colors.white38, size: 14),
                SizedBox(width: 8),
                Text('Filter...', style: TextStyle(color: Colors.white38, fontSize: 12)),
              ],
            ),
          ),

          const SizedBox(width: 24),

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
              child: Slider(value: 0.4, onChanged: (v) {}),
            ),
          ),
        ],
      ),
    );
  }
}
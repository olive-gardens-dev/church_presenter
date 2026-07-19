import 'package:flutter/material.dart';
import 'package:lumen_design/lumen_design.dart';

class SongsWorkspaceScreen extends StatefulWidget {
  const SongsWorkspaceScreen({super.key});

  @override
  State<SongsWorkspaceScreen> createState() => _SongsWorkspaceScreenState();
}

class _SongsWorkspaceScreenState extends State<SongsWorkspaceScreen> {
  int _activeSlideIndex = 1;
  String _selectedCategory = 'LEF Telugu Hymns';
  String _selectedFont = 'Roboto';
  String _selectedSongTitle = 'Good Grace';

  final List<String> _categories = [
    'All Categories',
    'LEF Telugu Hymns',
    'LEF English Chorus',
    'LEF English Hymns',
    'Sunday School',
    'Youth Fest 2025',
  ];

  final List<String> _availableFonts = [
    'Roboto',
    'Open Sans',
    'Lato',
    'Montserrat',
    'Noto Sans',
  ];

  final List<Map<String, String>> _mockSongsList = [
    {'title': 'Good Grace', 'number': '101', 'category': 'LEF English Chorus'},
    {'title': 'Way Maker', 'number': '102', 'category': 'LEF English Chorus'},
    {'title': 'Another In The Fire', 'number': '103', 'category': 'LEF English Chorus'},
    {'title': 'స్తుతింతును నా ప్రభువా', 'number': '01', 'category': 'LEF Telugu Hymns'},
    {'title': 'మహిమ నీకే నా దేవా', 'number': '02', 'category': 'LEF Telugu Hymns'},
    {'title': 'How Great Thou Art', 'number': '45', 'category': 'LEF English Hymns'},
  ];

  final List<Map<String, dynamic>> _mockLyricsCards = [
    {
      'type': 'Media',
      'label': 'Blank Background',
      'lyrics': '',
      'hotkey': '',
      'hasMedia': true,
      'duration': '0:30.00'
    },
    {
      'type': 'Verse 1',
      'label': 'Verse 1',
      'lyrics': 'PEOPLE COME TOGETHER\nSTRANGE AS NEIGHBOURS, OUR BLOOD IS ONE',
      'hotkey': 'A',
      'hasMedia': false,
      'hasMacro': true,
    },
    {
      'type': 'Verse 1',
      'label': 'Verse 1',
      'lyrics': 'LOOK AT THE CROSS BEFORE US\nSEE THE SINNER BOUND TO THE SON',
      'hotkey': '',
      'hasMedia': false,
      'hasMacro': false,
    },
    {
      'type': 'Chorus 1',
      'label': 'Chorus 1',
      'lyrics': "DON'T LET YOUR HEART BE TROUBLED\nHOLD YOUR HEAD UP HIGH",
      'hotkey': 'C',
      'hasMedia': false,
      'hasMacro': true,
    },
    {
      'type': 'Chorus 1',
      'label': 'Chorus 1',
      'lyrics': "DONT BE AFRAID FROM THE DARKNESS\nGOD IS MADLY IN LOVE WITH YOU",
      'hotkey': '',
      'hasMedia': false,
      'hasMacro': false,
    },
    {
      'type': 'Verse 2',
      'label': 'Verse 2',
      'lyrics': 'CREATE CLEAN HANDS WITHIN US\nPURIFY US O LORD ON HIGH',
      'hotkey': 'S',
      'hasMedia': false,
      'hasMacro': false,
    },
    {
      'type': 'Bridge 1',
      'label': 'Bridge 1',
      'lyrics': 'IF THE STARS WERE MADE TO WORSHIP\nSO WILL I SO WILL I',
      'hotkey': 'B',
      'hasMedia': false,
      'hasMacro': true,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Left: Sleek Futuristic Song Explorer
        _buildSongExplorer(),

        // Right: The Live-Fire Lyric Card Canvas
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildOmniHeader(),
                const SizedBox(height: 16),
                Expanded(
                  child: _buildLyricCanvas(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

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
          Container(
            width: 240,
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.black45,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white24),
            ),
            child: Row(
              children: const [
                Icon(Icons.search_rounded, color: Colors.white54, size: 16),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Search title, lyrics, index...',
                    style: TextStyle(color: Colors.white38, fontSize: 13),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 24),
          Container(width: 1, height: 24, color: Colors.white24),
          const SizedBox(width: 24),

          _buildCustomDropdown(
            icon: Icons.category_rounded,
            value: _selectedCategory,
            items: _categories,
            onChanged: (String? newValue) {
              if (newValue != null) {
                setState(() => _selectedCategory = newValue);
              }
            },
          ),
          const SizedBox(width: 16),
          _buildCustomDropdown(
            icon: Icons.font_download_rounded,
            value: _selectedFont,
            items: _availableFonts,
            onChanged: (String? newValue) {
              if (newValue != null) {
                setState(() => _selectedFont = newValue);
              }
            },
          ),

          const Spacer(),

          const Icon(Icons.wrap_text_rounded, color: Colors.white54, size: 18),
          const SizedBox(width: 16),
          const Icon(Icons.account_tree_rounded, color: Colors.white54, size: 18),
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
            fontSize: 14,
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
                  Text(item, style: const TextStyle(color: Colors.white, fontSize: 13)),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // UPDATED: SLEEK SONG EXPLORER
  // ==========================================
  Widget _buildSongExplorer() {
    final filteredSongs = _mockSongsList.where((song) {
      if (_selectedCategory == 'All Categories') return true;
      return song['category'] == _selectedCategory;
    }).toList();

    return Container(
      width: 260, // Match the Bible pane width
      decoration: const BoxDecoration(
        color: LumenColors.backgroundDark, // Flush dark background
        border: Border(right: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sleek Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TRACK DIRECTORY',
                  style: TextStyle(
                      color: Colors.white38,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.5
                  ),
                ),
                const SizedBox(height: 12),
                Container(height: 1, color: Colors.white10),
              ],
            ),
          ),

          // Song List
          Expanded(
            child: filteredSongs.isEmpty
                ? const Center(child: Text('No tracks loaded.', style: TextStyle(color: Colors.white38, fontSize: 12)))
                : ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: filteredSongs.length,
              itemBuilder: (context, index) {
                final song = filteredSongs[index];
                final isSelected = song['title'] == _selectedSongTitle;

                return InkWell(
                  onTap: () => setState(() => _selectedSongTitle = song['title']!),
                  child: Container(
                    color: isSelected ? Colors.white.withOpacity(0.03) : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        Text(
                          song['number']!,
                          style: TextStyle(
                            color: isSelected ? LumenColors.accentBlue : Colors.white38,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            song['title']!,
                            style: TextStyle(
                              color: isSelected ? Colors.white : Colors.white70,
                              fontSize: 14,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                            ),
                            overflow: TextOverflow.ellipsis,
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

  Widget _buildLyricCanvas() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 12.0),
          child: Row(
            children: [
              Text(
                _selectedSongTitle,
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
            itemCount: _mockLyricsCards.length,
            itemBuilder: (context, index) {
              return _buildLyricGridCard(index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLyricGridCard(int index) {
    final card = _mockLyricsCards[index];
    final isLive = index == _activeSlideIndex;

    Color sectionColor = LumenColors.accentBlue;
    if (card['type'].toString().contains('Chorus')) {
      sectionColor = LumenColors.danger;
    } else if (card['type'].toString().contains('Bridge')) {
      sectionColor = const Color(0xFF9B5DE5);
    } else if (card['type'] == 'Media') {
      sectionColor = const Color(0xFF6A4C93);
    }

    return GestureDetector(
      onTap: () => setState(() => _activeSlideIndex = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: isLive ? [
            BoxShadow(
              color: sectionColor.withOpacity(0.5),
              blurRadius: 12,
              spreadRadius: 2,
            )
          ] : [],
          border: Border.all(
            color: isLive ? sectionColor : Colors.white10,
            width: isLive ? 3 : 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            children: [
              card['type'] == 'Media'
                  ? Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF1F1C2C), Color(0xFF928DAB)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              )
                  : Container(color: Colors.black45),

              if (card['type'] != 'Media')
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

              if (card['type'] != 'Media')
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12.0),
                    child: Text(
                      card['lyrics'] as String,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: _selectedFont,
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),

              if (card['type'] == 'Media')
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.movie_creation_rounded, color: Colors.white70, size: 20),
                      const SizedBox(height: 6),
                      Text(card['duration'] as String, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                    ],
                  ),
                ),

              if (card['hotkey'].toString().isNotEmpty)
                Positioned(
                  top: 8,
                  left: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: LumenColors.accentAmber,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      card['hotkey'] as String,
                      style: const TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),

              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  children: [
                    if (card['hasMedia'] == true || card['type'] == 'Media')
                      const Padding(
                        padding: EdgeInsets.only(left: 4.0),
                        child: Icon(Icons.image_rounded, color: Colors.white38, size: 14),
                      ),
                    if (card['hasMacro'] == true)
                      const Padding(
                        padding: EdgeInsets.only(left: 4.0),
                        child: Icon(Icons.layers_rounded, color: LumenColors.accentAmber, size: 14),
                      ),
                  ],
                ),
              ),

              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  color: sectionColor.withOpacity(0.85),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${index + 1}  ${card['label']}',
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
}
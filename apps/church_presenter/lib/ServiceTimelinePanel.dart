import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:uuid/uuid.dart';
import 'package:songs_engine/song_engine.dart';
import 'package:presentation_engine/presentation_engine.dart'; // 🚨 FIX: Added missing import for livePresentationProvider
import 'src/controllers/worship_controllers.dart';

// =============================================================================
// MODELS
// =============================================================================

enum SegmentType { preService, worship, sermon, offering, prayer, communion, response, announcement, closing, custom }
enum TimelineItemType { header, song, bible, media, presentation, placeholder }

extension SegmentTypeLabel on SegmentType {
  String get label {
    switch (this) {
      case SegmentType.preService: return 'Pre-Service';
      case SegmentType.worship: return 'Worship';
      case SegmentType.sermon: return 'Sermon / Word';
      case SegmentType.offering: return 'Offering';
      case SegmentType.prayer: return 'Prayer';
      case SegmentType.communion: return 'Communion';
      case SegmentType.response: return 'Response';
      case SegmentType.announcement: return 'Announcements';
      case SegmentType.closing: return 'Closing';
      case SegmentType.custom: return 'Custom';
    }
  }
  Color get color {
    switch (this) {
      case SegmentType.preService: return const Color(0xFF4B5563);
      case SegmentType.worship: return const Color(0xFF2563EB);
      case SegmentType.sermon: return const Color(0xFF6B5846);
      case SegmentType.offering: return const Color(0xFF16A34A);
      case SegmentType.prayer: return const Color(0xFF9333EA);
      case SegmentType.communion: return const Color(0xFFDC2626);
      case SegmentType.response: return const Color(0xFF0891B2);
      case SegmentType.announcement: return const Color(0xFFEA580C);
      case SegmentType.closing: return const Color(0xFF6B7280);
      case SegmentType.custom: return const Color(0xFF374151);
    }
  }
  IconData get icon {
    switch (this) {
      case SegmentType.preService: return Icons.schedule_rounded;
      case SegmentType.worship: return Icons.music_note_rounded;
      case SegmentType.sermon: return Icons.book_rounded;
      case SegmentType.offering: return Icons.volunteer_activism_rounded;
      case SegmentType.prayer: return Icons.self_improvement_rounded;
      case SegmentType.communion: return Icons.water_drop_rounded;
      case SegmentType.response: return Icons.connect_without_contact_rounded;
      case SegmentType.announcement: return Icons.campaign_rounded;
      case SegmentType.closing: return Icons.logout_rounded;
      case SegmentType.custom: return Icons.folder_rounded;
    }
  }
}

class ServiceSegment {
  final String id;
  String title;
  final SegmentType type;
  bool isExpanded;
  List<TimelineItem> items;

  ServiceSegment({
    required this.id,
    required this.title,
    required this.type,
    this.isExpanded = true,
    List<TimelineItem>? items,
  }) : items = items ?? [];
}

class TimelineItem {
  final String id;
  String title;
  final TimelineItemType type;
  String? contentId;
  String? libraryName;
  bool isHidden;
  bool hasWarning;
  int slideCount;
  String? language;

  TimelineItem({
    required this.id,
    required this.title,
    required this.type,
    this.contentId,
    this.libraryName,
    this.isHidden = false,
    this.hasWarning = false,
    this.slideCount = 0,
    this.language,
  });
}

// =============================================================================
// PROVIDERS
// =============================================================================

final serviceSegmentsProvider = StateProvider<List<ServiceSegment>>((ref) => []);
final activeItemIdProvider = StateProvider<String?>((ref) => null);
final activeSegmentIdProvider = StateProvider<String?>((ref) => null);
final _sidebarSearchQueryProvider = StateProvider<String>((ref) => '');
final _libraryExpandedProvider = StateProvider<bool>((ref) => true);
final _playlistsExpandedProvider = StateProvider<bool>((ref) => true);
final _activeLibrarySectionProvider = StateProvider<String>((ref) => 'songs');

// =============================================================================
// MAIN WIDGET
// =============================================================================

class ServiceTimelinePanel extends ConsumerStatefulWidget {
  const ServiceTimelinePanel({super.key});

  @override
  ConsumerState<ServiceTimelinePanel> createState() => _ServiceTimelinePanelState();
}

class _ServiceTimelinePanelState extends ConsumerState<ServiceTimelinePanel> {
  double _splitHeight = 340.0;
  final Uuid _uuid = const Uuid();
  bool _isSeeded = false;
  String? _editingId;
  final TextEditingController _editCtrl = TextEditingController();
  final FocusNode _editFocus = FocusNode();
  String? _dragTargetSegmentId;
  int? _dragTargetIndex;

  @override
  void initState() {
    super.initState();
    _editFocus.addListener(() {
      if (!_editFocus.hasFocus && _editingId != null) _commitEdit();
    });
  }

  @override
  void dispose() {
    _editCtrl.dispose();
    _editFocus.dispose();
    super.dispose();
  }

  // ── SEEDING ──────────────────────────────────────────────────────────────────

  void _seedService(List<WorshipContent> songs) {
    if (_isSeeded) return;
    _isSeeded = true;

    final segments = <ServiceSegment>[
      ServiceSegment(
        id: _uuid.v4(), type: SegmentType.preService, title: 'Pre-Service',
        items: [
          TimelineItem(id: _uuid.v4(), title: 'Welcome Loop', type: TimelineItemType.media, libraryName: 'Media'),
          TimelineItem(id: _uuid.v4(), title: '5 Min Countdown', type: TimelineItemType.media, libraryName: 'Media'),
          TimelineItem(id: _uuid.v4(), title: 'Announcements', type: TimelineItemType.presentation, libraryName: 'Presentations'),
        ],
      ),
      ServiceSegment(
        id: _uuid.v4(), type: SegmentType.worship, title: 'Worship Set',
        items: songs.take(4).map((s) => TimelineItem(
          id: _uuid.v4(), title: s.title, type: TimelineItemType.song,
          contentId: s.id, libraryName: 'Songs',
          slideCount: s.masterSections.length,
          language: s.language,
        )).toList(),
      ),
      ServiceSegment(
        id: _uuid.v4(), type: SegmentType.sermon, title: 'The Word',
        items: [
          TimelineItem(id: _uuid.v4(), title: 'Sermon Notes', type: TimelineItemType.presentation, libraryName: 'Presentations'),
        ],
      ),
    ];

    Future.microtask(() {
      if (!mounted) return;
      ref.read(serviceSegmentsProvider.notifier).state = segments;

      // Auto-select first song
      final firstSong = segments
          .expand((s) => s.items)
          .where((i) => i.contentId != null)
          .firstOrNull;
      if (firstSong != null) _selectItem(firstSong);
    });
  }

  // ── SELECTION ─────────────────────────────────────────────────────────────────

  void _selectItem(TimelineItem item) {
    ref.read(activeItemIdProvider.notifier).state = item.id;
    if (item.contentId != null) {
      final songs = ref.read(worshipSearchResultsProvider).valueOrNull ?? [];
      final song = songs.where((s) => s.id == item.contentId).firstOrNull;
      if (song != null) {
        ref.read(selectedWorshipContentProvider.notifier).state = song;
        ref.read(activeArrangementIdProvider.notifier).state = null;
      }
    }
  }

  // ── EDITING ───────────────────────────────────────────────────────────────────

  void _startEdit(String id, String current) {
    setState(() { _editingId = id; _editCtrl.text = current; });
    Future.delayed(const Duration(milliseconds: 40), () {
      _editFocus.requestFocus();
      _editCtrl.selection = TextSelection(baseOffset: 0, extentOffset: _editCtrl.text.length);
    });
  }

  void _commitEdit() {
    if (_editingId == null) return;
    final val = _editCtrl.text.trim();
    if (val.isNotEmpty) {
      final segs = List<ServiceSegment>.from(ref.read(serviceSegmentsProvider));
      for (final seg in segs) {
        if (seg.id == _editingId) { seg.title = val; break; }
        for (final item in seg.items) {
          if (item.id == _editingId) { item.title = val; break; }
        }
      }
      ref.read(serviceSegmentsProvider.notifier).state = segs;
    }
    setState(() => _editingId = null);
  }

  // ── SEGMENT OPERATIONS ────────────────────────────────────────────────────────

  void _addSegment(SegmentType type) {
    final segs = List<ServiceSegment>.from(ref.read(serviceSegmentsProvider));
    segs.add(ServiceSegment(id: _uuid.v4(), type: type, title: type.label));
    ref.read(serviceSegmentsProvider.notifier).state = segs;
  }

  void _removeSegment(String id) {
    final segs = ref.read(serviceSegmentsProvider).where((s) => s.id != id).toList();
    ref.read(serviceSegmentsProvider.notifier).state = segs;
  }

  void _removeItem(String segId, String itemId) {
    final segs = List<ServiceSegment>.from(ref.read(serviceSegmentsProvider));
    final seg = segs.firstWhere((s) => s.id == segId);
    seg.items.removeWhere((i) => i.id == itemId);
    ref.read(serviceSegmentsProvider.notifier).state = [...segs];
    if (ref.read(activeItemIdProvider) == itemId) {
      ref.read(activeItemIdProvider.notifier).state = null;
    }
  }

  void _addSongToService(WorshipContent song) {
    final segs = List<ServiceSegment>.from(ref.read(serviceSegmentsProvider));
    // Try to add to worship segment first, else first segment, else create one
    ServiceSegment? target = segs.where((s) => s.type == SegmentType.worship).firstOrNull;
    target ??= segs.isNotEmpty ? segs.first : null;
    if (target == null) {
      target = ServiceSegment(id: _uuid.v4(), type: SegmentType.worship, title: 'Worship Set');
      segs.add(target);
    }
    target.items.add(TimelineItem(
      id: _uuid.v4(), title: song.title, type: TimelineItemType.song,
      contentId: song.id, libraryName: 'Songs',
      slideCount: song.masterSections.length, language: song.language,
    ));
    ref.read(serviceSegmentsProvider.notifier).state = [...segs];
  }

  // ── CONTEXT MENUS ─────────────────────────────────────────────────────────────

  void _showSegmentContextMenu(BuildContext ctx, ServiceSegment seg, Offset pos) {
    showMenu<String>(
      context: ctx,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 200, pos.dy + 200),
      color: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      items: [
        _mi('rename', Icons.edit_rounded, 'Rename'),
        _mi('toggle', seg.isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            seg.isExpanded ? 'Collapse' : 'Expand'),
        const PopupMenuDivider(), // 🚨 FIX: Removed <String> constraint
        _mi('delete', Icons.delete_rounded, 'Remove Segment', color: LumenColors.danger),
      ],
    ).then((v) {
      if (v == 'rename') _startEdit(seg.id, seg.title);
      if (v == 'toggle') {
        final segs = List<ServiceSegment>.from(ref.read(serviceSegmentsProvider));
        segs.firstWhere((s) => s.id == seg.id).isExpanded = !seg.isExpanded;
        ref.read(serviceSegmentsProvider.notifier).state = [...segs];
      }
      if (v == 'delete') _removeSegment(seg.id);
    });
  }

  void _showItemContextMenu(BuildContext ctx, ServiceSegment seg, TimelineItem item, Offset pos) {
    showMenu<String>(
      context: ctx,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 200, pos.dy + 200),
      color: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      items: [
        _mi('present', Icons.play_arrow_rounded, 'Present'),
        _mi('rename', Icons.edit_rounded, 'Rename'),
        _mi('duplicate', Icons.content_copy_rounded, 'Duplicate'),
        const PopupMenuDivider(), // 🚨 FIX: Removed <String> constraint
        _mi('remove', Icons.remove_circle_outline_rounded, 'Remove from Service', color: LumenColors.danger),
      ],
    ).then((v) {
      if (v == 'present') _selectItem(item);
      if (v == 'rename') _startEdit(item.id, item.title);
      if (v == 'duplicate') {
        final segs = List<ServiceSegment>.from(ref.read(serviceSegmentsProvider));
        final s = segs.firstWhere((s) => s.id == seg.id);
        final idx = s.items.indexWhere((i) => i.id == item.id);
        s.items.insert(idx + 1, TimelineItem(
          id: _uuid.v4(), title: '${item.title} (copy)', type: item.type,
          contentId: item.contentId, libraryName: item.libraryName,
          slideCount: item.slideCount, language: item.language,
        ));
        ref.read(serviceSegmentsProvider.notifier).state = [...segs];
      }
      if (v == 'remove') _removeItem(seg.id, item.id);
    });
  }

  PopupMenuItem<String> _mi(String value, IconData icon, String label, {Color? color}) =>
      PopupMenuItem<String>(value: value, child: Row(children: [
        Icon(icon, size: 14, color: color ?? Colors.white60),
        const SizedBox(width: 8),
        Text(label, style: TextStyle(color: color ?? Colors.white, fontSize: 12)),
      ]));

  // ── ADD SEGMENT MENU ──────────────────────────────────────────────────────────

  void _showAddSegmentMenu(BuildContext ctx, Offset pos) {
    showMenu<SegmentType>(
      context: ctx,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx + 220, pos.dy + 400),
      color: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      items: SegmentType.values.map((t) => PopupMenuItem<SegmentType>(
        value: t,
        child: Row(children: [
          Container(
            width: 24, height: 24,
            decoration: BoxDecoration(color: t.color.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
            child: Icon(t.icon, size: 13, color: t.color),
          ),
          const SizedBox(width: 8),
          Text(t.label, style: const TextStyle(color: Colors.white, fontSize: 12)),
        ]),
      )).toList(),
    ).then((t) { if (t != null) _addSegment(t); });
  }

  // =============================================================================
  // BUILD
  // =============================================================================

  @override
  Widget build(BuildContext context) {
    ref.watch(worshipSearchResultsProvider).whenData((songs) => _seedService(songs));

    return Container(
      width: 268,
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1C),
        border: Border(right: BorderSide(color: Colors.white10)),
      ),
      child: LayoutBuilder(builder: (ctx, constraints) {
        final safeTop = _splitHeight.clamp(100.0, constraints.maxHeight - 80.0);
        return Column(children: [
          // ── TOP: LIBRARY NAVIGATOR ──
          SizedBox(height: safeTop, child: _buildLibraryNav()),

          // ── RESIZER ──
          MouseRegion(
            cursor: SystemMouseCursors.resizeUpDown,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: (d) => setState(() => _splitHeight += d.delta.dy),
              child: Container(
                height: 6, color: Colors.transparent,
                child: const Center(child: Divider(color: Colors.white12, height: 1)),
              ),
            ),
          ),

          // ── BOTTOM: SERVICE TIMELINE ──
          Expanded(child: _buildServiceTimeline()),

          // ── FILTER BAR ──
          _buildFilterBar(),
        ]);
      }),
    );
  }

  // =============================================================================
  // LIBRARY NAVIGATOR (Top Panel)
  // =============================================================================

  Widget _buildLibraryNav() {
    final query = ref.watch(_sidebarSearchQueryProvider);
    final activeSection = ref.watch(_activeLibrarySectionProvider);

    return Column(children: [
      // Search bar
      Container(
        height: 40,
        margin: const EdgeInsets.fromLTRB(8, 8, 8, 4),
        child: TextField(
          style: const TextStyle(color: Colors.white, fontSize: 12),
          decoration: InputDecoration(
            hintText: 'Search library…',
            hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
            prefixIcon: const Icon(Icons.search_rounded, color: Colors.white38, size: 15),
            filled: true, fillColor: Colors.black26,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
            isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          ),
          onChanged: (v) => ref.read(_sidebarSearchQueryProvider.notifier).state = v,
        ),
      ),

      // Section tabs
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(children: [
          _navTab('Songs', 'songs', activeSection),
          const SizedBox(width: 4),
          _navTab('Bible', 'bible', activeSection),
          const SizedBox(width: 4),
          _navTab('Media', 'media', activeSection),
        ]),
      ),

      const Divider(color: Colors.white10, height: 1),

      // Content
      Expanded(child: activeSection == 'songs'
          ? _buildSongsLibrary(query)
          : activeSection == 'bible'
          ? _buildBibleLibrary()
          : _buildMediaLibrary()),
    ]);
  }

  Widget _navTab(String label, String key, String active) {
    final isActive = active == key;
    return GestureDetector(
      onTap: () => ref.read(_activeLibrarySectionProvider.notifier).state = key,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? LumenColors.accentBlue : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(label, style: TextStyle(
          color: isActive ? Colors.white : Colors.white54, fontSize: 11,
          fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
        )),
      ),
    );
  }

  Widget _buildSongsLibrary(String query) {
    final songsAsync = ref.watch(worshipSearchResultsProvider);
    return songsAsync.when(
      loading: () => const Center(child: SizedBox(width: 16, height: 16,
          child: CircularProgressIndicator(strokeWidth: 1.5, color: LumenColors.accentBlue))),
      error: (e, _) => Center(child: Text('Error: $e', style: const TextStyle(color: Colors.red, fontSize: 11))),
      data: (songs) {
        final filtered = query.isEmpty ? songs
            : songs.where((s) => s.title.toLowerCase().contains(query.toLowerCase())).toList();
        if (filtered.isEmpty) return const Center(
            child: Text('No songs found', style: TextStyle(color: Colors.white38, fontSize: 12)));

        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 4),
          itemCount: filtered.length,
          itemBuilder: (ctx, i) {
            final song = filtered[i];
            return _SongLibraryTile(
              song: song,
              onTap: () {
                ref.read(selectedWorshipContentProvider.notifier).state = song;
                ref.read(activeArrangementIdProvider.notifier).state = null;
              },
              onAddToService: () => _addSongToService(song),
            );
          },
        );
      },
    );
  }

  Widget _buildBibleLibrary() {
    return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.book_rounded, color: Colors.white12, size: 28),
      SizedBox(height: 8),
      Text('Bible search available\nin the Bible workspace', textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4)),
    ]));
  }

  Widget _buildMediaLibrary() {
    return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.movie_rounded, color: Colors.white12, size: 28),
      SizedBox(height: 8),
      Text('Media library available\nin the Media workspace', textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white38, fontSize: 11, height: 1.4)),
    ]));
  }

  // =============================================================================
  // SERVICE TIMELINE (Bottom Panel)
  // =============================================================================

  Widget _buildServiceTimeline() {
    final segments = ref.watch(serviceSegmentsProvider);
    final activeItemId = ref.watch(activeItemIdProvider);
    final totalItems = segments.fold<int>(0, (sum, s) => sum + s.items.length);

    return Column(children: [
      // Timeline header
      Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: const BoxDecoration(
          color: Color(0xFF222224),
          border: Border(bottom: BorderSide(color: Colors.white10)),
        ),
        child: Row(children: [
          const Icon(Icons.view_timeline_rounded, color: Colors.white38, size: 13),
          const SizedBox(width: 6),
          const Text('SERVICE', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(3)),
            child: Text('$totalItems', style: const TextStyle(color: Colors.white54, fontSize: 10, fontWeight: FontWeight.w600)),
          ),
          const Spacer(),
          GestureDetector(
            onTapUp: (d) => _showAddSegmentMenu(context, d.globalPosition),
            child: const Padding(
              padding: EdgeInsets.all(4),
              child: Icon(Icons.add_rounded, color: Colors.white38, size: 15),
            ),
          ),
        ]),
      ),

      // Segment list
      Expanded(
        child: segments.isEmpty
            ? _buildEmptyTimeline()
            : ReorderableListView.builder(
          padding: const EdgeInsets.only(bottom: 16),
          onReorder: (oldIndex, newIndex) {
            if (newIndex > oldIndex) newIndex -= 1;
            final list = List<ServiceSegment>.from(segments);
            list.insert(newIndex, list.removeAt(oldIndex));
            ref.read(serviceSegmentsProvider.notifier).state = list;
          },
          itemCount: segments.length,
          itemBuilder: (ctx, i) {
            final seg = segments[i];
            return _buildSegmentBlock(ctx, seg, activeItemId, key: ValueKey(seg.id));
          },
        ),
      ),
    ]);
  }

  Widget _buildEmptyTimeline() {
    return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.playlist_add_rounded, color: Colors.white12, size: 36),
      const SizedBox(height: 12),
      const Text('No service built yet', style: TextStyle(color: Colors.white38, fontSize: 12)),
      const SizedBox(height: 8),
      TextButton.icon(
        icon: const Icon(Icons.add_rounded, size: 13),
        label: const Text('Add Segment', style: TextStyle(fontSize: 11)),
        style: TextButton.styleFrom(foregroundColor: LumenColors.accentBlue,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6)),
        onPressed: () => _showAddSegmentMenu(context, const Offset(60, 300)),
      ),
    ]));
  }

  Widget _buildSegmentBlock(BuildContext ctx, ServiceSegment seg, String? activeItemId, {required Key key}) {
    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Segment Header ──
        GestureDetector(
          onTap: () {
            final segs = List<ServiceSegment>.from(ref.read(serviceSegmentsProvider));
            segs.firstWhere((s) => s.id == seg.id).isExpanded = !seg.isExpanded;
            ref.read(serviceSegmentsProvider.notifier).state = [...segs];
          },
          onSecondaryTapUp: (d) => _showSegmentContextMenu(ctx, seg, d.globalPosition),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            color: seg.type.color.withOpacity(0.85),
            child: Row(children: [
              Icon(seg.type.icon, size: 11, color: Colors.white70),
              const SizedBox(width: 6),
              Expanded(
                child: _editingId == seg.id
                    ? SizedBox(height: 22, child: TextField(
                  controller: _editCtrl, focusNode: _editFocus,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
                  onSubmitted: (_) => _commitEdit(),
                ))
                    : Text(seg.title, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.3), overflow: TextOverflow.ellipsis),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(3)),
                child: Text('${seg.items.length}', style: const TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 4),
              Icon(seg.isExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 13, color: Colors.white60),
            ]),
          ),
        ),

        // ── Items ──
        if (seg.isExpanded)
          ...seg.items.asMap().entries.map((e) {
            final idx = e.key;
            final item = e.value;
            final isActive = item.id == activeItemId;
            return _buildTimelineItem(ctx, seg, item, isActive, idx);
          }),

        // ── Drop target indicator ──
        if (_dragTargetSegmentId == seg.id && seg.isExpanded)
          Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(color: LumenColors.accentBlue, borderRadius: BorderRadius.circular(1))),
      ],
    );
  }

  Widget _buildTimelineItem(BuildContext ctx, ServiceSegment seg, TimelineItem item, bool isActive, int index) {
    final icon = _itemIcon(item.type);
    final iconColor = _itemColor(item.type);

    return DragTarget<String>(
      onWillAcceptWithDetails: (details) => details.data != item.id,
      onAcceptWithDetails: (details) {
        final segs = List<ServiceSegment>.from(ref.read(serviceSegmentsProvider));
        // Find source
        String? srcSegId;
        TimelineItem? srcItem;
        for (final s in segs) {
          for (final i in s.items) {
            if (i.id == details.data) { srcSegId = s.id; srcItem = i; break; }
          }
          if (srcSegId != null) break;
        }
        if (srcSegId == null || srcItem == null) return;
        segs.firstWhere((s) => s.id == srcSegId).items.removeWhere((i) => i.id == srcItem!.id);
        final targetSeg = segs.firstWhere((s) => s.id == seg.id);
        targetSeg.items.insert(index, srcItem);
        ref.read(serviceSegmentsProvider.notifier).state = [...segs];
      },
      builder: (ctx, candidates, _) {
        return Draggable<String>(
          data: item.id,
          feedback: Material(
            color: Colors.transparent,
            child: Opacity(opacity: 0.85, child: Container(
              width: 260, height: 42,
              decoration: BoxDecoration(
                color: LumenColors.surfaceElevatedDark,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: LumenColors.accentBlue, width: 1),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                Icon(icon, size: 13, color: iconColor),
                const SizedBox(width: 8),
                Expanded(child: Text(item.title, style: const TextStyle(color: Colors.white, fontSize: 12),
                    overflow: TextOverflow.ellipsis)),
              ]),
            )),
          ),
          childWhenDragging: Opacity(opacity: 0.3, child: _itemTile(ctx, seg, item, isActive, icon, iconColor)),
          child: _itemTile(ctx, seg, item, isActive, icon, iconColor),
        );
      },
    );
  }

  Widget _itemTile(BuildContext ctx, ServiceSegment seg, TimelineItem item, bool isActive,
      IconData icon, Color iconColor) {
    return GestureDetector(
      onTap: () => _selectItem(item),
      onDoubleTap: () => _startEdit(item.id, item.title),
      onSecondaryTapUp: (d) => _showItemContextMenu(ctx, seg, item, d.globalPosition),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        decoration: BoxDecoration(
          color: isActive ? LumenColors.accentBlue.withOpacity(0.2) : Colors.transparent,
          border: isActive ? const Border(left: BorderSide(color: LumenColors.accentBlue, width: 3)) : null,
        ),
        padding: EdgeInsets.fromLTRB(isActive ? 9 : 12, 7, 12, 7),
        child: Row(children: [
          Container(
            width: 22, height: 22,
            decoration: BoxDecoration(color: iconColor.withOpacity(0.15), borderRadius: BorderRadius.circular(4)),
            child: Icon(icon, size: 12, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _editingId == item.id
                ? SizedBox(height: 18, child: TextField(
              controller: _editCtrl, focusNode: _editFocus,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
              onSubmitted: (_) => _commitEdit(),
            ))
                : Text(item.title,
                style: TextStyle(
                  color: isActive ? Colors.white : Colors.white70, // 🚨 FIX: Colors.white80 -> Colors.white70
                  fontSize: 12, fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                ), overflow: TextOverflow.ellipsis),
            if (item.language != null && item.language!.isNotEmpty)
              Text(item.language!, style: const TextStyle(color: Colors.white38, fontSize: 10)),
          ])),

          // Meta
          Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (isActive) const Icon(Icons.sensors_rounded, size: 12, color: LumenColors.accentBlue),
            if (item.slideCount > 0 && !isActive)
              Text('${item.slideCount}s', style: const TextStyle(color: Colors.white24, fontSize: 10)),
            if (item.hasWarning)
              const Icon(Icons.warning_amber_rounded, size: 11, color: LumenColors.warning),
          ]),
        ]),
      ),
    );
  }

  IconData _itemIcon(TimelineItemType type) {
    switch (type) {
      case TimelineItemType.song: return Icons.music_note_rounded;
      case TimelineItemType.bible: return Icons.menu_book_rounded;
      case TimelineItemType.media: return Icons.movie_rounded;
      case TimelineItemType.presentation: return Icons.slideshow_rounded;
      default: return Icons.article_rounded;
    }
  }

  Color _itemColor(TimelineItemType type) {
    switch (type) {
      case TimelineItemType.song: return LumenColors.accentBlue;
      case TimelineItemType.bible: return LumenColors.accentEmerald;
      case TimelineItemType.media: return LumenColors.accentPurple;
      case TimelineItemType.presentation: return LumenColors.accentAmber;
      default: return Colors.white38;
    }
  }

  // ── FILTER BAR ────────────────────────────────────────────────────────────────

  Widget _buildFilterBar() {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Color(0xFF1A1A1C),
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Row(children: [
        const Icon(Icons.filter_list_rounded, color: Colors.white38, size: 14),
        const SizedBox(width: 6),
        const Text('Filter', style: TextStyle(color: Colors.white38, fontSize: 11)),
        const Spacer(),
        // Live indicator
        Consumer(builder: (ctx, ref, _) {
          final liveState = ref.watch(livePresentationProvider); // 🚨 FIX: Presentation_engine.dart is imported at the top now
          if (liveState.content == null) return const SizedBox.shrink();
          return Row(children: [
            Container(width: 6, height: 6, decoration: const BoxDecoration(
                color: LumenColors.danger, shape: BoxShape.circle)),
            const SizedBox(width: 4),
            Text(liveState.content!.title,
              style: const TextStyle(color: LumenColors.danger, fontSize: 10, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
          ]);
        }),
      ]),
    );
  }
}

// =============================================================================
// SONG LIBRARY TILE
// =============================================================================

class _SongLibraryTile extends StatefulWidget {
  final WorshipContent song;
  final VoidCallback onTap;
  final VoidCallback onAddToService;
  const _SongLibraryTile({required this.song, required this.onTap, required this.onAddToService});

  @override
  State<_SongLibraryTile> createState() => _SongLibraryTileState();
}

class _SongLibraryTileState extends State<_SongLibraryTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          color: _hovered ? Colors.white.withOpacity(0.06) : Colors.transparent,
          child: Row(children: [
            Container(
              width: 26, height: 26,
              decoration: BoxDecoration(
                color: LumenColors.accentBlue.withOpacity(0.15),
                borderRadius: BorderRadius.circular(5),
              ),
              child: const Icon(Icons.music_note_rounded, size: 13, color: LumenColors.accentBlue),
            ),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.song.title,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
                  overflow: TextOverflow.ellipsis),
              Text(widget.song.language,
                  style: const TextStyle(color: Colors.white38, fontSize: 10)),
            ])),
            if (_hovered)
              InkWell(
                onTap: widget.onAddToService,
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: LumenColors.accentBlue.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Icon(Icons.add_rounded, size: 13, color: LumenColors.accentBlue),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
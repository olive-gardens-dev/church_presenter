import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:presentation_engine/presentation_engine.dart';
import 'package:songs_engine/song_engine.dart';
import '../../ServiceTimelinePanel.dart';
import '../controllers/worship_controllers.dart';

// =============================================================================
// PROVIDERS (Home-local state)
// =============================================================================

enum SlideViewMode { grid, list, reflow }
final _slideViewModeProvider = StateProvider<SlideViewMode>((ref) => SlideViewMode.grid);
final _previewPanelOpenProvider = StateProvider<bool>((ref) => true);
final _commandPaletteOpenProvider = StateProvider<bool>((ref) => false);
final _commandQueryProvider = StateProvider<String>((ref) => '');
final _showNextIndicatorProvider = StateProvider<bool>((ref) => true);

// =============================================================================
// HOME WORKSPACE
// =============================================================================

class HomeWorkspaceScreen extends ConsumerStatefulWidget {
  const HomeWorkspaceScreen({super.key});

  @override
  ConsumerState<HomeWorkspaceScreen> createState() => _HomeWorkspaceScreenState();
}

class _HomeWorkspaceScreenState extends ConsumerState<HomeWorkspaceScreen>
    with SingleTickerProviderStateMixin {
  final FocusNode _keyFocus = FocusNode();
  final TextEditingController _cmdCtrl = TextEditingController();
  late AnimationController _liveFlashCtrl;

  @override
  void initState() {
    super.initState();
    _keyFocus.requestFocus();
    _liveFlashCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _keyFocus.dispose();
    _cmdCtrl.dispose();
    _liveFlashCtrl.dispose();
    super.dispose();
  }

  // ── KEYBOARD ─────────────────────────────────────────────────────────────────

  void _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final isCmdOpen = ref.read(_commandPaletteOpenProvider);

    // Cmd+K — command palette
    if ((HardwareKeyboard.instance.isMetaPressed || HardwareKeyboard.instance.isControlPressed) &&
        event.logicalKey == LogicalKeyboardKey.keyK) {
      ref.read(_commandPaletteOpenProvider.notifier).state = !isCmdOpen;
      return;
    }

    // ESC — close palette or clear
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (isCmdOpen) { ref.read(_commandPaletteOpenProvider.notifier).state = false; return; }
      ref.read(livePresentationProvider.notifier).clearAudience();
      return;
    }

    if (isCmdOpen) return;

    // Space / Right → Next
    if (event.logicalKey == LogicalKeyboardKey.space ||
        event.logicalKey == LogicalKeyboardKey.arrowRight) {
      final count = ref.read(liveGeneratedSlidesProvider).length;
      ref.read(livePresentationProvider.notifier).nextSlide(count);
    }
    // Left → Previous
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      ref.read(livePresentationProvider.notifier).previousSlide();
    }
    // B → Black
    if (event.logicalKey == LogicalKeyboardKey.keyB) {
      ref.read(livePresentationProvider.notifier).blankToBlack();
    }
  }

  // ── SEMANTIC COLORS ───────────────────────────────────────────────────────────

  Color _sectionColor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('verse') || lower.contains('v') && lower.contains(RegExp(r'\d'))) return const Color(0xFF2563EB);
    if (lower.contains('chorus') || lower.startsWith('c')) return const Color(0xFFDC2626);
    if (lower.contains('bridge') || lower.startsWith('b')) return const Color(0xFF9333EA);
    if (lower.contains('pre')) return const Color(0xFFEA580C);
    if (lower.contains('tag') || lower.contains('end') || lower.startsWith('t')) return const Color(0xFF16A34A);
    if (lower.contains('intro')) return const Color(0xFF0891B2);
    if (lower.contains('outro')) return const Color(0xFF6B7280);
    return const Color(0xFF4B5563);
  }

  String _sectionHotkey(String name) {
    final match = RegExp(r'([A-Za-z])[\s_-]*(\d*)').firstMatch(name.trim());
    if (match == null) return name.substring(0, 1).toUpperCase();
    return '${match.group(1)!.toUpperCase()}${match.group(2) ?? ''}';
  }

  // =============================================================================
  // BUILD
  // =============================================================================

  @override
  Widget build(BuildContext context) {
    final isCmdOpen = ref.watch(_commandPaletteOpenProvider);
    final isPrevOpen = ref.watch(_previewPanelOpenProvider);

    return KeyboardListener(
      focusNode: _keyFocus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Stack(children: [
        Row(children: [
          // Left: Service Timeline
          const ServiceTimelinePanel(),

          // Center: Operator Workspace
          Expanded(child: Column(children: [
            _buildPresenterHeader(),
            Expanded(child: Row(children: [
              Expanded(child: _buildSlideArea()),
              if (isPrevOpen) _buildPreviewColumn(),
            ])),
            _buildOperatorBar(),
          ])),
        ]),

        // Command palette overlay
        if (isCmdOpen) _buildCommandPalette(),
      ]),
    );
  }

  // =============================================================================
  // PRESENTER HEADER
  // =============================================================================

  Widget _buildPresenterHeader() {
    final contentAsync = ref.watch(activeWorshipContentProvider);
    final content = contentAsync.valueOrNull;
    final liveState = ref.watch(livePresentationProvider);
    final isPrevOpen = ref.watch(_previewPanelOpenProvider);
    final viewMode = ref.watch(_slideViewModeProvider);

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      child: Row(children: [
        // Content icon + title
        Container(
          width: 34, height: 34,
          decoration: BoxDecoration(
            color: LumenColors.accentBlue.withOpacity(0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            content?.type == 'bible' ? Icons.menu_book_rounded : Icons.music_note_rounded,
            color: LumenColors.accentBlue, size: 17,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(content?.title ?? 'No item selected',
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis),
          Text(
            content != null
                ? '${content.language}  ·  ${content.masterSections.length} sections'
                : 'Select an item from the service timeline',
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ])),

        // Live status badge
        if (liveState.content != null) ...[
          AnimatedBuilder(
            animation: _liveFlashCtrl,
            builder: (_, __) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: liveState.isBlack
                    ? Colors.black.withOpacity(0.8)
                    : LumenColors.danger.withOpacity(0.15 + 0.1 * _liveFlashCtrl.value),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: liveState.isBlack ? Colors.white24 : LumenColors.danger),
              ),
              child: Row(children: [
                Container(width: 6, height: 6, decoration: BoxDecoration(
                  color: liveState.isBlack ? Colors.white38 : LumenColors.danger,
                  shape: BoxShape.circle,
                )),
                const SizedBox(width: 6),
                Text(liveState.isBlack ? 'BLACK' : 'LIVE',
                    style: TextStyle(
                      color: liveState.isBlack ? Colors.white38 : LumenColors.danger,
                      fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1.2,
                    )),
              ]),
            ),
          ),
          const SizedBox(width: 12),
        ],

        // View mode toggle
        Container(
          decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white10)),
          child: Row(children: [
            _viewToggleBtn(Icons.grid_view_rounded, SlideViewMode.grid, viewMode),
            _viewToggleBtn(Icons.view_list_rounded, SlideViewMode.list, viewMode),
            _viewToggleBtn(Icons.wrap_text_rounded, SlideViewMode.reflow, viewMode),
          ]),
        ),
        const SizedBox(width: 12),

        // Preview toggle
        _HeaderBtn(
          icon: isPrevOpen ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          tooltip: '${isPrevOpen ? "Hide" : "Show"} Preview',
          onTap: () => ref.read(_previewPanelOpenProvider.notifier).state = !isPrevOpen,
          active: isPrevOpen,
        ),
        const SizedBox(width: 8),
        _HeaderBtn(icon: Icons.movie_creation_outlined, tooltip: 'Background', onTap: () {}),
        _HeaderBtn(icon: Icons.account_tree_outlined, tooltip: 'Arrangement', onTap: () {}),
        _HeaderBtn(icon: Icons.timer_outlined, tooltip: 'Timers', onTap: () {}),
      ]),
    );
  }

  Widget _viewToggleBtn(IconData icon, SlideViewMode mode, SlideViewMode current) {
    final isActive = mode == current;
    return GestureDetector(
      onTap: () => ref.read(_slideViewModeProvider.notifier).state = mode,
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: isActive ? LumenColors.accentBlue.withOpacity(0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Icon(icon, size: 15, color: isActive ? LumenColors.accentBlue : Colors.white38),
      ),
    );
  }

  // =============================================================================
  // SLIDE AREA
  // =============================================================================

  Widget _buildSlideArea() {
    final viewMode = ref.watch(_slideViewModeProvider);
    final slides = ref.watch(generatedSlidesProvider);
    final liveState = ref.watch(livePresentationProvider);
    final contentAsync = ref.watch(activeWorshipContentProvider);
    final content = contentAsync.valueOrNull;

    if (contentAsync.isLoading) {
      return const Center(child: SizedBox(width: 20, height: 20,
          child: CircularProgressIndicator(strokeWidth: 1.5, color: LumenColors.accentBlue)));
    }

    if (slides.isEmpty) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.queue_music_rounded, color: Colors.white12, size: 48),
        const SizedBox(height: 16),
        const Text('Select a song from the service timeline', style: TextStyle(color: Colors.white38, fontSize: 14)),
        const SizedBox(height: 8),
        const Text('Press ⌘K to search', style: TextStyle(color: Colors.white24, fontSize: 12)),
      ]));
    }

    switch (viewMode) {
      case SlideViewMode.grid:
        return _buildSlideGrid(slides, liveState, content);
      case SlideViewMode.list:
        return _buildSlideList(slides, liveState, content);
      case SlideViewMode.reflow:
        return _buildReflowView(slides, liveState, content);
    }
  }

  // ── GRID VIEW ─────────────────────────────────────────────────────────────────

  Widget _buildSlideGrid(List<PresentationSlide> slides, LivePresentationState liveState, WorshipContent? content) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 300,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 16 / 9,
      ),
      itemCount: slides.length,
      itemBuilder: (ctx, i) => _buildSlideCard(ctx, slides[i], i, liveState, content, compact: false),
    );
  }

  // ── LIST VIEW ─────────────────────────────────────────────────────────────────

  Widget _buildSlideList(List<PresentationSlide> slides, LivePresentationState liveState, WorshipContent? content) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: slides.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (ctx, i) {
        final slide = slides[i];
        final isLive = liveState.content?.id == content?.id && liveState.slideIndex == i;
        final isNext = liveState.content?.id == content?.id && liveState.slideIndex + 1 == i;
        final color = _sectionColor(slide.sectionName);
        final text = slide.content.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();

        return GestureDetector(
          onTap: () { if (content != null) ref.read(livePresentationProvider.notifier).goLive(content, i, null); },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isLive ? LumenColors.accentBlue.withOpacity(0.15) : Colors.white.withOpacity(0.03),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: isLive ? LumenColors.accentBlue : isNext ? Colors.white24 : Colors.white10,
                width: isLive ? 1.5 : 1,
              ),
            ),
            child: Row(children: [
              // Section badge
              Container(
                width: 32, height: 32,
                decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(5)),
                child: Center(child: Text(_sectionHotkey(slide.sectionName),
                    style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w900))),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(text,
                  style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
                  maxLines: 2, overflow: TextOverflow.ellipsis)),
              const SizedBox(width: 12),
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text('${i + 1}', style: const TextStyle(color: Colors.white38, fontSize: 11)),
                if (isLive) const Icon(Icons.sensors_rounded, size: 14, color: LumenColors.accentBlue),
                if (isNext && !isLive) const Text('NEXT', style: TextStyle(color: Colors.white38, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
              ]),
            ]),
          ),
        );
      },
    );
  }

  // ── REFLOW VIEW ───────────────────────────────────────────────────────────────

  Widget _buildReflowView(List<PresentationSlide> slides, LivePresentationState liveState, WorshipContent? content) {
    // Group slides by section
    final Map<String, List<MapEntry<int, PresentationSlide>>> grouped = {};
    for (var i = 0; i < slides.length; i++) {
      final s = slides[i];
      grouped.putIfAbsent(s.sectionName, () => []).add(MapEntry(i, s));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: grouped.length,
      itemBuilder: (ctx, gi) {
        final sectionName = grouped.keys.elementAt(gi);
        final sectionSlides = grouped[sectionName]!;
        final color = _sectionColor(sectionName);

        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Section label
          Padding(
            // FIX: Removed const keyword from EdgeInsets.only since gi is dynamic
            padding: EdgeInsets.only(bottom: 8, top: gi == 0 ? 0 : 16),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: color.withOpacity(0.2), borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: color.withOpacity(0.5))),
                child: Text(sectionName, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              Text('${sectionSlides.length} slides', style: const TextStyle(color: Colors.white24, fontSize: 10)),
            ]),
          ),

          // Slides in section
          Wrap(spacing: 8, runSpacing: 8, children: sectionSlides.map((e) {
            final i = e.key; final slide = e.value;
            return SizedBox(
              width: 200,
              child: _buildSlideCard(ctx, slide, i, liveState, content, compact: true),
            );
          }).toList()),
        ]);
      },
    );
  }

  // ── SLIDE CARD (shared by grid + reflow) ──────────────────────────────────────

  Widget _buildSlideCard(BuildContext ctx, PresentationSlide slide, int index,
      LivePresentationState liveState, WorshipContent? content, {required bool compact}) {
    final isLive = liveState.content?.id == content?.id && liveState.slideIndex == index;
    final isNext = liveState.content?.id == content?.id && liveState.slideIndex + 1 == index;
    final color = _sectionColor(slide.sectionName);
    final text = slide.content.replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
    final hotkey = _sectionHotkey(slide.sectionName);

    return GestureDetector(
      onTap: () {
        if (content != null) {
          ref.read(livePresentationProvider.notifier).goLive(content, index, null);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: isLive ? Colors.black : const Color(0xFF1A1A1C),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: isLive ? color : (isNext ? Colors.white38 : Colors.white10),
            width: isLive ? 2.5 : isNext ? 1.5 : 1,
          ),
          boxShadow: isLive ? [BoxShadow(color: color.withOpacity(0.5), blurRadius: 18, spreadRadius: 1)] : [],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(children: [
            // Section color bar (top)
            Positioned(top: 0, left: 0, right: 0, child: Container(height: 3, color: color)),

            // Section badge
            Positioned(top: 10, left: 10, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: color.withOpacity(0.25), borderRadius: BorderRadius.circular(3),
                border: Border.all(color: color.withOpacity(0.5)),
              ),
              child: Text(hotkey, style: TextStyle(color: color, fontSize: compact ? 8 : 9, fontWeight: FontWeight.w900)),
            )),

            // Live badge
            if (isLive) Positioned(top: 10, right: 10, child: Row(children: [
              Container(width: 6, height: 6, decoration: const BoxDecoration(color: LumenColors.danger, shape: BoxShape.circle)),
              const SizedBox(width: 3),
              const Text('LIVE', style: TextStyle(color: LumenColors.danger, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
            ])),

            // Next badge
            if (isNext && !isLive) Positioned(top: 10, right: 10,
                child: const Text('NEXT', style: TextStyle(color: Colors.white38, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 0.8))),

            // Lyrics content
            Positioned.fill(child: Center(child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 22, 12, 26),
              child: Text(
                text, textAlign: TextAlign.center,
                style: TextStyle(
                  color: isLive ? Colors.white : Colors.white70,
                  fontSize: compact ? 11 : 13,
                  fontWeight: isLive ? FontWeight.bold : FontWeight.w500,
                  height: 1.45,
                ),
                maxLines: compact ? 3 : 4,
                overflow: TextOverflow.ellipsis,
              ),
            ))),

            // Bottom info bar
            Positioned(bottom: 0, left: 0, right: 0, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              color: isLive ? color.withOpacity(0.85) : Colors.black54,
              child: Row(children: [
                Text('${index + 1}  ·  ${slide.sectionName}',
                    style: const TextStyle(color: Colors.white60, fontSize: 9, fontWeight: FontWeight.w600)),
                const Spacer(),
                if (isLive) const Icon(Icons.sensors_rounded, color: Colors.white, size: 11),
              ]),
            )),
          ]),
        ),
      ),
    );
  }

  // =============================================================================
  // PREVIEW COLUMN (right side)
  // =============================================================================

  Widget _buildPreviewColumn() {
    final liveState = ref.watch(livePresentationProvider);
    final slides = ref.watch(liveGeneratedSlidesProvider);
    final content = liveState.content;

    String currentText = '';
    String nextText = '';
    if (content != null && slides.isNotEmpty && liveState.slideIndex < slides.length) {
      currentText = slides[liveState.slideIndex].content
          .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
      if (liveState.slideIndex + 1 < slides.length) {
        nextText = slides[liveState.slideIndex + 1].content
            .replaceAll(RegExp(r'<br>', caseSensitive: false), '\n').trim();
      }
    }

    return Container(
      width: 280,
      decoration: const BoxDecoration(
        color: LumenColors.surfaceDark,
        border: Border(left: BorderSide(color: Colors.white10)),
      ),
      child: Column(children: [
        // Preview header
        Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white10))),
          child: Row(children: [
            const Icon(Icons.monitor_rounded, size: 13, color: Colors.white38),
            const SizedBox(width: 6),
            const Text('LIVE MONITOR', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            const Spacer(),
            Container(
              width: 7, height: 7,
              decoration: BoxDecoration(
                color: content != null ? LumenColors.danger : Colors.white24,
                shape: BoxShape.circle,
              ),
            ),
          ]),
        ),

        // CURRENT slide preview
        _PreviewPanel(
          label: 'CURRENT',
          text: currentText,
          contentTitle: content?.title,
          isLive: content != null && !liveState.isBlack,
          isBlack: liveState.isBlack,
          accentColor: LumenColors.danger,
        ),

        const Divider(color: Colors.white10, height: 1),

        // NEXT slide preview
        _PreviewPanel(
          label: 'NEXT',
          text: nextText,
          contentTitle: content?.title,
          isLive: false,
          isBlack: false,
          accentColor: Colors.white24,
        ),

        const Divider(color: Colors.white10, height: 1),

        // History
        Expanded(child: _buildHistory()),
      ]),
    );
  }

  Widget _buildHistory() {
    final history = ref.watch(presentationHistoryProvider);
    if (history.isEmpty) return const Center(
        child: Text('No history yet', style: TextStyle(color: Colors.white24, fontSize: 11)));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(
        padding: EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Text('RECENT', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
      ),
      Expanded(child: ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: history.length,
        itemBuilder: (ctx, i) {
          final item = history[i];
          return ListTile(
            dense: true,
            leading: const Icon(Icons.history_rounded, size: 14, color: Colors.white38),
            title: Text(item.content.title,
                style: const TextStyle(color: Colors.white60, fontSize: 12), overflow: TextOverflow.ellipsis),
            subtitle: Text(_timeAgo(item.timestamp),
                style: const TextStyle(color: Colors.white38, fontSize: 10)),
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
            onTap: () {
              ref.read(selectedWorshipContentProvider.notifier).state = item.content;
              ref.read(activeArrangementIdProvider.notifier).state = null;
            },
          );
        },
      )),
    ]);
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    return '${diff.inHours}h ago';
  }

  // =============================================================================
  // OPERATOR BAR
  // =============================================================================

  Widget _buildOperatorBar() {
    final liveState = ref.watch(livePresentationProvider);
    final slides = ref.watch(liveGeneratedSlidesProvider);
    final totalSlides = slides.length;
    final currentIdx = liveState.slideIndex;
    final hasLive = liveState.content != null;

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        border: Border(top: BorderSide(color: Colors.white10)),
      ),
      child: Row(children: [
        // Transport controls
        _TransportBtn(
          icon: Icons.skip_previous_rounded,
          label: 'PREV',
          tooltip: 'Previous slide  ←',
          onTap: () => ref.read(livePresentationProvider.notifier).previousSlide(),
          enabled: hasLive && currentIdx > 0,
        ),
        const SizedBox(width: 8),

        // CLEAR
        _TransportBtn(
          icon: Icons.cancel_presentation_rounded,
          label: 'CLEAR',
          tooltip: 'Clear audience  Esc',
          onTap: () => ref.read(livePresentationProvider.notifier).clearAudience(),
          color: LumenColors.danger,
          enabled: hasLive,
        ),
        const SizedBox(width: 8),

        // NEXT
        _TransportBtn(
          icon: Icons.skip_next_rounded,
          label: 'NEXT',
          tooltip: 'Next slide  Space',
          onTap: () => ref.read(livePresentationProvider.notifier).nextSlide(totalSlides),
          isPrimary: true,
          enabled: hasLive && currentIdx < totalSlides - 1,
        ),
        const SizedBox(width: 12),

        // Slide counter
        if (hasLive) Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(5)),
          child: Text('${currentIdx + 1} / $totalSlides',
              style: const TextStyle(color: Colors.white54, fontSize: 11, fontFamily: 'monospace')),
        ),

        const Spacer(),
        Container(width: 1, height: 32, color: Colors.white10),
        const Spacer(),

        // Black toggle
        _BarBtn(
          icon: Icons.rectangle_rounded,
          label: 'BLACK',
          tooltip: 'Blank to black  B',
          active: liveState.isBlack,
          onTap: () => ref.read(livePresentationProvider.notifier).blankToBlack(),
        ),
        const SizedBox(width: 8),

        // Tools
        _BarBtn(icon: Icons.layers_rounded, label: 'THEMES', tooltip: 'Theme Studio', onTap: () {}),
        const SizedBox(width: 8),
        _BarBtn(icon: Icons.settings_input_hdmi_rounded, label: 'OUTPUTS', tooltip: 'Output Configuration', onTap: () {}),
        const SizedBox(width: 8),
        _BarBtn(icon: Icons.search_rounded, label: '⌘K', tooltip: 'Command Palette (⌘K)',
            onTap: () => ref.read(_commandPaletteOpenProvider.notifier).state = true),
      ]),
    );
  }

  // =============================================================================
  // COMMAND PALETTE
  // =============================================================================

  Widget _buildCommandPalette() {
    final query = ref.watch(_commandQueryProvider);
    final songsAsync = ref.watch(worshipSearchResultsProvider);
    final songs = songsAsync.valueOrNull ?? [];
    final filtered = query.isEmpty ? songs.take(6).toList()
        : songs.where((s) => s.title.toLowerCase().contains(query.toLowerCase())).take(8).toList();

    return Positioned.fill(
      child: GestureDetector(
        onTap: () => ref.read(_commandPaletteOpenProvider.notifier).state = false,
        behavior: HitTestBehavior.opaque,
        child: Container(
          color: Colors.black.withOpacity(0.75),
          child: Center(
            child: GestureDetector(
              onTap: () {}, // Don't close on inner tap
              child: Container(
                width: 580,
                constraints: const BoxConstraints(maxHeight: 500),
                decoration: BoxDecoration(
                  color: LumenColors.surfaceElevatedDark,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                  boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 40, spreadRadius: 10)],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  // Search input
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(children: [
                      const Icon(CupertinoIcons.search, color: LumenColors.accentBlue, size: 20),
                      const SizedBox(width: 14),
                      Expanded(child: TextField(
                        controller: _cmdCtrl,
                        autofocus: true,
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w300),
                        decoration: const InputDecoration(
                          hintText: 'Search songs, Bible, actions…',
                          hintStyle: TextStyle(color: Colors.white24, fontSize: 20),
                          border: InputBorder.none, isDense: true,
                        ),
                        onChanged: (v) => ref.read(_commandQueryProvider.notifier).state = v,
                      )),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(4)),
                        child: const Text('ESC', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                    ]),
                  ),
                  const Divider(color: Colors.white10, height: 20),

                  // Results
                  if (filtered.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Row(children: [
                        const Text('SONGS', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                        const SizedBox(width: 8),
                        Text('${filtered.length} results', style: const TextStyle(color: Colors.white24, fontSize: 10)),
                      ]),
                    ),
                    ...filtered.map((song) => _CmdResult(
                      icon: Icons.music_note_rounded,
                      title: song.title,
                      subtitle: '${song.language}  ·  ${song.masterSections.length} sections',
                      color: LumenColors.accentBlue,
                      onTap: () {
                        ref.read(selectedWorshipContentProvider.notifier).state = song;
                        ref.read(activeArrangementIdProvider.notifier).state = null;
                        ref.read(_commandPaletteOpenProvider.notifier).state = false;
                        _cmdCtrl.clear();
                        ref.read(_commandQueryProvider.notifier).state = '';
                      },
                    )),
                  ] else ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, 20),
                      child: Text('No results found', style: TextStyle(color: Colors.white38, fontSize: 13)),
                    ),
                  ],

                  // Quick actions
                  if (query.isEmpty) ...[
                    const Divider(color: Colors.white10, height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                      child: const Text('ACTIONS', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                    ),
                    _CmdResult(
                      icon: Icons.cancel_presentation_rounded,
                      title: 'Clear Audience Screen',
                      subtitle: 'Remove current live content',
                      color: LumenColors.danger,
                      onTap: () {
                        ref.read(livePresentationProvider.notifier).clearAudience();
                        ref.read(_commandPaletteOpenProvider.notifier).state = false;
                      },
                    ),
                    _CmdResult(
                      icon: Icons.rectangle_rounded,
                      title: 'Black Screen',
                      subtitle: 'Toggle blank to black',
                      color: Colors.white38,
                      onTap: () {
                        ref.read(livePresentationProvider.notifier).blankToBlack();
                        ref.read(_commandPaletteOpenProvider.notifier).state = false;
                      },
                    ),
                    const SizedBox(height: 8),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// PREVIEW PANEL WIDGET
// =============================================================================

class _PreviewPanel extends StatelessWidget {
  final String label;
  final String text;
  final String? contentTitle;
  final bool isLive;
  final bool isBlack;
  final Color accentColor;
  const _PreviewPanel({required this.label, required this.text, this.contentTitle,
    required this.isLive, required this.isBlack, required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 130,
      padding: const EdgeInsets.all(12),
      color: Colors.transparent,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: accentColor, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(color: accentColor, fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
        ]),
        const SizedBox(height: 8),
        Expanded(child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: isBlack ? Colors.black : Colors.black87,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: isLive ? accentColor.withOpacity(0.4) : Colors.white10),
          ),
          child: Center(child: Padding(
            padding: const EdgeInsets.all(8),
            child: text.isEmpty
                ? const Icon(Icons.crop_landscape_rounded, color: Colors.white12, size: 20)
                : Text(text, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 11, height: 1.4),
                maxLines: 4, overflow: TextOverflow.ellipsis),
          )),
        )),
      ]),
    );
  }
}

// =============================================================================
// SMALL HELPER WIDGETS
// =============================================================================

class _HeaderBtn extends StatelessWidget {
  final IconData icon; final String tooltip; final VoidCallback onTap; final bool active;
  const _HeaderBtn({required this.icon, required this.tooltip, required this.onTap, this.active = false});
  @override
  Widget build(BuildContext context) => Tooltip(message: tooltip, child: InkWell(
    borderRadius: BorderRadius.circular(6), onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: active ? LumenColors.accentBlue.withOpacity(0.15) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Icon(icon, color: active ? LumenColors.accentBlue : Colors.white54, size: 17),
    ),
  ));
}

class _TransportBtn extends StatelessWidget {
  final IconData icon; final String label; final String tooltip;
  final VoidCallback onTap; final bool isPrimary; final Color? color; final bool enabled;
  const _TransportBtn({required this.icon, required this.label, required this.tooltip,
    required this.onTap, this.isPrimary = false, this.color, this.enabled = true});
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: isPrimary
            ? (enabled ? LumenColors.accentBlue : LumenColors.accentBlue.withOpacity(0.3))
            : (color?.withOpacity(enabled ? 0.15 : 0.07) ?? Colors.white.withOpacity(enabled ? 0.08 : 0.04)),
        foregroundColor: isPrimary ? Colors.white : (color ?? Colors.white),
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        minimumSize: const Size(0, 40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
      ),
      onPressed: enabled ? onTap : null,
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8)),
    ),
  );
}

class _BarBtn extends StatelessWidget {
  final IconData icon; final String label; final String tooltip;
  final VoidCallback onTap; final bool active;
  const _BarBtn({required this.icon, required this.label, required this.tooltip,
    required this.onTap, this.active = false});
  @override
  Widget build(BuildContext context) => Tooltip(message: tooltip, child: InkWell(
    borderRadius: BorderRadius.circular(6), onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? Colors.white.withOpacity(0.15) : Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: active ? Colors.white38 : Colors.white10),
      ),
      child: Row(children: [
        Icon(icon, size: 14, color: active ? Colors.white : Colors.white54),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: active ? Colors.white : Colors.white54,
            fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
      ]),
    ),
  ));
}

class _CmdResult extends StatelessWidget {
  final IconData icon; final String title; final String subtitle;
  final Color color; final VoidCallback onTap;
  const _CmdResult({required this.icon, required this.title, required this.subtitle,
    required this.color, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      hoverColor: Colors.white.withOpacity(0.05),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
        child: Row(children: [
          Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(7)),
            child: Icon(icon, size: 15, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
            Text(subtitle, style: const TextStyle(color: Colors.white38, fontSize: 11)),
          ])),
          const Icon(Icons.arrow_forward_ios_rounded, size: 11, color: Colors.white24),
        ]),
      ),
    ),
  );
}
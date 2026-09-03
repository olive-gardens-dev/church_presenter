import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:songs_engine/song_engine.dart';
import '../../controllers/worship_controllers.dart';
import 'reflow_state.dart';
import 'reflow_text_panel.dart';
import 'reflow_grid_panel.dart';

class ReflowWorkspaceScreen extends ConsumerStatefulWidget {
  final WorshipContent content;
  final VoidCallback onClose;

  const ReflowWorkspaceScreen({super.key, required this.content, required this.onClose});

  @override
  ConsumerState<ReflowWorkspaceScreen> createState() => _ReflowWorkspaceScreenState();
}

class _ReflowWorkspaceScreenState extends ConsumerState<ReflowWorkspaceScreen> {
  double _leftPanelWidth = 500.0;
  double _textScale = 1.0;
  double _gridDensity = 0.5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(reflowControllerProvider.notifier).initialize(widget.content);
    });
  }

  Future<void> _handleSave() async {
    // Isolated Transactional Save
    await ref.read(reflowControllerProvider.notifier).save();
    // Refresh the local UI selection
    ref.read(selectedWorshipContentProvider.notifier).state = ref.read(reflowControllerProvider)?.draft;
    widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reflowControllerProvider);
    if (state == null) return const Scaffold(backgroundColor: Color(0xFF141414), body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      backgroundColor: const Color(0xFF141414),
      body: Column(
        children: [
          // ── HEADER ──
          Container(
            height: 48, padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(color: Color(0xFF2E2E2E), border: Border(bottom: BorderSide(color: Colors.black, width: 1))),
            child: Row(
              children: [
                const Text('Reflow Editor', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
                const SizedBox(width: 16), Container(width: 1, height: 20, color: Colors.white24), const SizedBox(width: 16),
                Text(state.draft.title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                if (state.isDirty) const Padding(padding: EdgeInsets.only(left: 8), child: Icon(Icons.circle, color: LumenColors.accentBlue, size: 8)),
                const Spacer(),
                IconButton(icon: const Icon(Icons.undo_rounded, color: Colors.white54, size: 18), onPressed: state.undoStack.isNotEmpty ? () => ref.read(reflowControllerProvider.notifier).undo() : null, tooltip: 'Undo'),
                IconButton(icon: const Icon(Icons.redo_rounded, color: Colors.white54, size: 18), onPressed: state.redoStack.isNotEmpty ? () => ref.read(reflowControllerProvider.notifier).redo() : null, tooltip: 'Redo'),
                const SizedBox(width: 16),
                OutlinedButton(style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12)), onPressed: widget.onClose, child: const Text('Cancel', style: TextStyle(fontSize: 12))),
                const SizedBox(width: 8),
                ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: LumenColors.accentBlue, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)), onPressed: _handleSave, child: const Text('Save', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold))),
              ],
            ),
          ),

          // ── WORKSPACE ──
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: _leftPanelWidth, child: ReflowTextPanel(textScale: _textScale)),
                MouseRegion(
                  cursor: SystemMouseCursors.resizeLeftRight,
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) => setState(() => _leftPanelWidth = (_leftPanelWidth + d.delta.dx).clamp(300.0, 1000.0)),
                    child: Container(width: 8, color: Colors.black, child: Center(child: Container(width: 2, color: Colors.white12))),
                  ),
                ),
                Expanded(child: ReflowGridPanel(gridDensity: _gridDensity)),
              ],
            ),
          ),

          // ── BOTTOM TOOLBAR ──
          Container(
            height: 40, padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: const BoxDecoration(color: Color(0xFF262626), border: Border(top: BorderSide(color: Colors.black, width: 1))),
            child: Row(
              children: [
                const Icon(Icons.text_fields_rounded, color: Colors.white38, size: 16), const SizedBox(width: 8),
                SizedBox(width: 120, child: SliderTheme(data: SliderThemeData(thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), trackHeight: 2, activeTrackColor: Colors.white54, thumbColor: Colors.white), child: Slider(value: _textScale, min: 0.5, max: 2.0, onChanged: (v) => setState(() => _textScale = v)))),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.white10, foregroundColor: Colors.white, minimumSize: const Size(0, 28), padding: const EdgeInsets.symmetric(horizontal: 12)),
                  onPressed: () {
                    final s = ref.read(reflowControllerProvider);
                    if (s != null) ref.read(reflowControllerProvider.notifier).splitSlide(s.focusedSectionIndex ?? s.draft.masterSections.length - 1, s.draft.masterSections.last.contentRaw.length);
                  },
                  icon: const Icon(Icons.keyboard_return_rounded, size: 14), label: const Text('Insert Slide Break', style: TextStyle(fontSize: 11)),
                ),
                const Spacer(),
                const Icon(Icons.grid_view_rounded, color: Colors.white38, size: 16), const SizedBox(width: 8),
                SizedBox(width: 120, child: SliderTheme(data: SliderThemeData(thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), trackHeight: 2, activeTrackColor: Colors.white54, thumbColor: Colors.white), child: Slider(value: _gridDensity, min: 0.2, max: 1.0, onChanged: (v) => setState(() => _gridDensity = v)))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
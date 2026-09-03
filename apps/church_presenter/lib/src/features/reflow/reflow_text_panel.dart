import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'reflow_state.dart';

class ReflowTextPanel extends ConsumerStatefulWidget {
  final double textScale;
  const ReflowTextPanel({super.key, required this.textScale});

  @override
  ConsumerState<ReflowTextPanel> createState() => _ReflowTextPanelState();
}

class _ReflowTextPanelState extends ConsumerState<ReflowTextPanel> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, TextEditingController> _controllers = {};
  final Map<int, FocusNode> _focusNodes = {};
  int _lastStructureVersion = -1;

  @override
  void dispose() {
    _scrollController.dispose();
    for (var c in _controllers.values) { c.dispose(); }
    for (var f in _focusNodes.values) { f.dispose(); }
    super.dispose();
  }

  void _handleKeyPress(KeyEvent event, int index, String text) {
    if (event is! KeyDownEvent) return;
    final ctrl = ref.read(reflowControllerProvider.notifier);

    // Alt + Enter -> Split Slide
    if (event.logicalKey == LogicalKeyboardKey.enter && HardwareKeyboard.instance.isAltPressed) {
      final cursor = _controllers[index]?.selection.baseOffset ?? text.length;
      ctrl.splitSlide(index, cursor);
      return;
    }

    // Backspace at line start -> Merge with previous
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      final cursor = _controllers[index]?.selection.baseOffset ?? -1;
      if (cursor == 0 && index > 0) {
        ctrl.mergeWithPrevious(index);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(reflowControllerProvider);
    if (state == null) return const SizedBox.shrink();

    final sections = state.draft.masterSections;

    // 🚨 BUG 2 FIX: Only re-sync text if a structural transaction occurred!
    final forceSync = state.structureVersion != _lastStructureVersion;
    if (forceSync) _lastStructureVersion = state.structureVersion;

    return Container(
      color: const Color(0xFF1F1F1F),
      child: ListView.builder(
        controller: _scrollController,
        itemCount: sections.length,
        itemBuilder: (context, index) {
          final sec = sections[index];
          final color = getReflowSemanticColor(sec.name);
          bool isFirstInGroup = index == 0 || sections[index - 1].name != sec.name;
          final rowBgColor = index % 2 == 0 ? const Color(0xFF2A2A2A) : const Color(0xFF222222);

          _controllers.putIfAbsent(index, () => TextEditingController());
          _focusNodes.putIfAbsent(index, () => FocusNode());

          // 🚨 ONLY OVERWRITE TEXT DURING A STRUCTURAL SYNC
          if (forceSync) {
            final oldSelection = _controllers[index]!.selection;
            _controllers[index]!.text = sec.contentRaw;
            if (oldSelection.isValid && oldSelection.baseOffset <= sec.contentRaw.length) {
              _controllers[index]!.selection = oldSelection;
            }
          }

          if (state.focusedSectionIndex == index && !_focusNodes[index]!.hasFocus) {
            _focusNodes[index]!.requestFocus();
          }

          return Container(
            color: rowBgColor,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Vertical Group Tab
                  SizedBox(
                    width: 24,
                    child: Stack(
                      children: [
                        Positioned(right: 0, top: 0, bottom: 0, child: Container(width: 4, color: color)),
                        if (isFirstInGroup)
                          Positioned(
                            right: 4, top: 0,
                            child: Container(
                              decoration: BoxDecoration(color: color, borderRadius: const BorderRadius.only(topLeft: Radius.circular(4), bottomLeft: Radius.circular(4))),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                              child: RotatedBox(quarterTurns: 3, child: Text(sec.name, style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold, letterSpacing: 1.0))),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Text Area
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(width: 30, padding: const EdgeInsets.only(top: 14), alignment: Alignment.topCenter, child: Text('${index + 1}.', style: const TextStyle(color: Colors.white38, fontSize: 13, fontWeight: FontWeight.bold))),
                        Expanded(
                          child: Focus(
                            onKeyEvent: (node, event) {
                              _handleKeyPress(event, index, sec.contentRaw);
                              return KeyEventResult.ignored;
                            },
                            child: TextField(
                              controller: _controllers[index],
                              focusNode: _focusNodes[index],
                              maxLines: null,
                              style: TextStyle(color: Colors.white, fontSize: 16 * widget.textScale, height: 1.5),
                              decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.fromLTRB(0, 14, 16, 14)),
                              onChanged: (val) => ref.read(reflowControllerProvider.notifier).updateText(index, val),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
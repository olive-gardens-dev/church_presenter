import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'reflow_state.dart';
import 'reflow_context_menus.dart'; // 🚨 IMPORTED PROPERLY

class ReflowGridPanel extends ConsumerWidget {
  final double gridDensity;
  const ReflowGridPanel({super.key, required this.gridDensity});

  Color _getGroupColor(String groupName) {
    final lower = groupName.toLowerCase();
    if (lower.contains('verse')) return const Color(0xFF2079D6);
    if (lower.contains('chorus')) return const Color(0xFFC72844);
    if (lower.contains('bridge') || lower.contains('pre')) return const Color(0xFFD67B20);
    if (lower.contains('tag') || lower.contains('end') || lower.contains('intro') || lower.contains('outro') || lower.contains('interlude') || lower.contains('vamp') || lower.contains('turnaround')) return const Color(0xFF16A34A);
    if (lower.contains('blank')) return const Color(0xFF404040);
    return const Color(0xFF606060);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(reflowControllerProvider);
    if (state == null) return const SizedBox.shrink();

    final sections = state.draft.masterSections;

    // CrossAxis mapping based on density slider (0.2 to 1.0)
    final crossAxisExtent = 180.0 + (gridDensity * 200.0);

    return Container(
      color: const Color(0xFF141414),
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: crossAxisExtent,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 16 / 10,
        ),
        itemCount: sections.length,
        itemBuilder: (context, index) {
          final sec = sections[index];
          final color = _getGroupColor(sec.name);
          final isFocused = state.focusedSectionIndex == index;

          bool isFirstInGroup = index == 0 || sections[index - 1].name != sec.name;
          String hotkey = sec.name.substring(0, 1).toUpperCase();
          if (sec.name.contains(RegExp(r'[0-9]'))) {
            hotkey += sec.name.replaceAll(RegExp(r'[^0-9]'), '');
          }

          return GestureDetector(
            // 🚨 ROUTES TO THE SEPARATED CONTEXT MENU
            onSecondaryTapUp: (d) => ReflowContextMenu.showForSlide(context, ref, index, d.globalPosition, sec.name),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: isFocused ? Colors.blueAccent : Colors.transparent,
                  width: isFocused ? 2 : 1,
                ),
              ),
              child: Stack(
                children: [
                  // Checkerboard Transparent BG
                  Positioned.fill(
                    child: CustomPaint(painter: _CheckerboardPainter()),
                  ),

                  // Text
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 20.0),
                      child: Text(
                        sec.contentRaw,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold, height: 1.3),
                        maxLines: 5,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),

                  // Top Left Hotkey
                  if (isFirstInGroup)
                    Positioned(
                      top: 0, left: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        color: color,
                        child: Text(hotkey, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                    ),

                  // Bottom Info Band
                  Positioned(
                    bottom: 0, left: 0, right: 0,
                    child: Container(
                      height: 22,
                      color: color,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text('${index + 1}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                          if (isFirstInGroup) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                sec.name,
                                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ]
                        ],
                      ),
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

class _CheckerboardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const double squareSize = 12.0;
    final Paint lightPaint = Paint()..color = const Color(0xFF2A2A2A);
    final Paint darkPaint = Paint()..color = const Color(0xFF222222);

    for (double y = 0; y < size.height; y += squareSize) {
      for (double x = 0; x < size.width; x += squareSize) {
        final bool isLight = ((x / squareSize).floor() + (y / squareSize).floor()) % 2 == 0;
        canvas.drawRect(Rect.fromLTWH(x, y, squareSize, squareSize), isLight ? lightPaint : darkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
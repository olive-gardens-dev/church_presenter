import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'reflow_state.dart';

class ReflowContextMenu {
  static void showForSlide(BuildContext context, WidgetRef ref, int index, Offset position, String currentGroupName) {
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) => Stack(
        children: [
          Positioned(
            left: position.dx,
            top: position.dy,
            child: _ProContextMenuWidget(
              index: index,
              currentGroupName: currentGroupName,
              onAction: (action) {
                Navigator.pop(ctx);
                if (action == 'duplicate') ref.read(reflowControllerProvider.notifier).duplicateSlide(index);
                if (action == 'delete') ref.read(reflowControllerProvider.notifier).deleteSlide(index);
              },
              onGroupChanged: (groupName) {
                Navigator.pop(ctx);
                ref.read(reflowControllerProvider.notifier).changeGroup(index, groupName);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ProContextMenuWidget extends StatefulWidget {
  final int index;
  final String currentGroupName;
  final ValueChanged<String> onAction;
  final ValueChanged<String> onGroupChanged;

  const _ProContextMenuWidget({required this.index, required this.currentGroupName, required this.onAction, required this.onGroupChanged});

  @override
  State<_ProContextMenuWidget> createState() => _ProContextMenuWidgetState();
}

class _ProContextMenuWidgetState extends State<_ProContextMenuWidget> {
  bool _isGroupHovered = false;

  final List<String> _groupTypes = [
    'Verse', 'Verse 1', 'Verse 2', 'Verse 3', 'Verse 4', 'Verse 5', 'Verse 6',
    'Chorus', 'Chorus 1', 'Chorus 2', 'Chorus 3', 'Chorus 4',
    'Bridge', 'Bridge 1', 'Bridge 2', 'Bridge 3',
    'PreChorus', 'Tag', 'Intro', 'Ending', 'Outro', 'Interlude', 'Vamp', 'Turnaround', 'Blank'
  ];

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main Menu
          Container(
            width: 220,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF282828), // macOS Dark Menu Color
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.black54),
              boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 15, spreadRadius: 2)],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _menuItem('Edit Slide'),
                _menuItem('Disable', color: Colors.white54),
                const Divider(color: Colors.white12, height: 12),
                _menuItem('Themes', isFlyout: true),
                _menuItem('Transitions...', isFlyout: true),
                _menuItem('Hot Key...'),
                _menuItem('Go to Next Timer...'),
                const Divider(color: Colors.white12, height: 12),
                _menuItem('Add Action', isFlyout: true),
                _menuItem('Add Media Action...', isFlyout: true),

                // Group Flyout Trigger
                MouseRegion(
                  onEnter: (_) => setState(() => _isGroupHovered = true),
                  onExit: (_) { /* Kept open naturally by moving to the right */ },
                  child: Container(
                    color: _isGroupHovered ? const Color(0xFF0058D1) : Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: Row(
                      children: [
                        const Expanded(child: Text('Group', style: TextStyle(color: Colors.white, fontSize: 13))),
                        const Icon(Icons.arrow_right_rounded, color: Colors.white, size: 16),
                      ],
                    ),
                  ),
                ),

                _menuItem('Label', isFlyout: true),
                const Divider(color: Colors.white12, height: 12),
                _menuItem('Copy Text Style'),
                _menuItem('Paste Text Style', color: Colors.white38),
                const Divider(color: Colors.white12, height: 12),
                _menuItem('Cut', icon: Icons.cut_rounded),
                _menuItem('Copy', icon: Icons.copy_rounded),
                _menuItem('Paste', icon: Icons.paste_rounded),
                _menuItem('Duplicate', icon: Icons.control_point_duplicate_rounded, onTap: () => widget.onAction('duplicate')),
                _menuItem('Delete', icon: Icons.delete_rounded, color: const Color(0xFFFF453A), onTap: () => widget.onAction('delete')),
              ],
            ),
          ),

          // Flyout Submenu
          if (_isGroupHovered)
            Container(
              width: 180,
              margin: const EdgeInsets.only(left: 4, top: 180),
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF282828),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.black54),
                boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 15, spreadRadius: 2)],
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _menuItem('Edit...'),
                    _menuItem('Ungroup'),
                    const Divider(color: Colors.white12, height: 12),
                    ..._groupTypes.map((type) => InkWell(
                      onTap: () => widget.onGroupChanged(type),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 14, height: 14,
                              color: getReflowSemanticColor(type),
                            ),
                            const SizedBox(width: 12),
                            Text(type, style: const TextStyle(color: Colors.white, fontSize: 13)),
                            const Spacer(),
                            if (widget.currentGroupName == type) const Icon(Icons.check, color: Colors.white, size: 14),
                          ],
                        ),
                      ),
                    )),
                    const Divider(color: Colors.white12, height: 12),
                    _menuItem('Settings'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _menuItem(String title, {IconData? icon, Color color = Colors.white, bool isFlyout = false, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 8)],
            Expanded(child: Text(title, style: TextStyle(color: color, fontSize: 13))),
            if (isFlyout) Icon(Icons.arrow_right_rounded, size: 16, color: color),
          ],
        ),
      ),
    );
  }
}
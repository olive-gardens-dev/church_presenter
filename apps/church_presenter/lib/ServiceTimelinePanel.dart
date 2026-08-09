import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:uuid/uuid.dart';

// ==========================================
// DATA MODELS FOR DYNAMIC SIDEBAR & TIMELINE
// ==========================================
enum SidebarItemType { library, playlist, folder }
enum TimelineItemType { header, presentation, placeholder }

class SidebarNode {
  final String id;
  String title;
  final SidebarItemType type;
  String? parentId;
  bool isExpanded;

  SidebarNode({
    required this.id,
    required this.title,
    required this.type,
    this.parentId,
    this.isExpanded = true,
  });
}

class TimelineNode {
  final String id;
  String title;
  final TimelineItemType type;
  String collectionId;
  Color? color;
  String libraryName;
  bool isHidden;
  bool hasWarning;

  TimelineNode({
    required this.id,
    required this.title,
    required this.type,
    required this.collectionId,
    this.color,
    this.libraryName = '',
    this.isHidden = false,
    this.hasWarning = false,
  });
}

class ServiceTimelinePanel extends StatefulWidget {
  const ServiceTimelinePanel({super.key});

  @override
  State<ServiceTimelinePanel> createState() => _ServiceTimelinePanelState();
}

class _ServiceTimelinePanelState extends State<ServiceTimelinePanel> {
  double _topPanelHeight = 350.0;

  String? _activeSidebarId;
  String? _activeTimelineId;

  // Multi-select & Keyboard state
  final Set<String> _selectedTimelineIds = {};
  final FocusNode _timelineFocusNode = FocusNode();

  // Drag and Drop state
  int? _hoveredDropIndex;

  String? _editingNodeId;
  final TextEditingController _editController = TextEditingController();
  final FocusNode _editFocusNode = FocusNode();

  final List<SidebarNode> _libraries = [
    SidebarNode(id: 'lib_1', title: 'Sample 1', type: SidebarItemType.library),
    SidebarNode(id: 'lib_2', title: 'Default', type: SidebarItemType.library),
  ];

  final List<SidebarNode> _playlists = [
    SidebarNode(id: 'pl_1', title: 'Playlist', type: SidebarItemType.playlist),
    SidebarNode(id: 'f_1', title: 'Untitled Folder', type: SidebarItemType.folder),
    SidebarNode(id: 'pl_2', title: 'New Playlist 1', type: SidebarItemType.playlist, parentId: 'f_1'),
    SidebarNode(id: 'pl_3', title: 'Sample Playlist', type: SidebarItemType.playlist, parentId: 'f_1'),
  ];

  late final List<TimelineNode> _timelineNodes;

  final GlobalKey _addButtonKey = GlobalKey();
  final GlobalKey _timelineAddButtonKey = GlobalKey();
  final Uuid _uuid = const Uuid();
  Offset? _rightClickPosition;

  @override
  void initState() {
    super.initState();
    _activeSidebarId = 'pl_3';

    _timelineNodes = [
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'PreShow', type: TimelineItemType.header, color: const Color(0xFF5D9B3A)),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'Announcements', type: TimelineItemType.presentation, libraryName: 'Sample 1', hasWarning: true),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'Countdown', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'Music', type: TimelineItemType.header, color: const Color(0xFF3981C0)),
      TimelineNode(id: 'gg_id', collectionId: 'pl_3', title: 'Good Grace', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'Way Maker', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'Another In The Fire', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'Nothing Else', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'Presentation', type: TimelineItemType.header, color: const Color(0xFF6B5846)),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'Sample Presentation', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'pl_3', title: 'John 1_1-3 (ASB)', type: TimelineItemType.presentation, libraryName: 'Sample 1'),

      TimelineNode(id: _uuid.v4(), collectionId: 'lib_1', title: 'Announcements', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'lib_1', title: 'Countdown', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'lib_1', title: 'Good Grace', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'lib_1', title: 'Way Maker', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'lib_1', title: 'Another In The Fire', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'lib_1', title: 'Nothing Else', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'lib_1', title: 'Sample Presentation', type: TimelineItemType.presentation, libraryName: 'Sample 1'),
      TimelineNode(id: _uuid.v4(), collectionId: 'lib_1', title: 'John 1_1-3 (ASB)', type: TimelineItemType.presentation, libraryName: 'Sample 1'),

      TimelineNode(id: _uuid.v4(), collectionId: 'lib_2', title: 'Default Template Presentation', type: TimelineItemType.presentation, libraryName: 'Default'),
    ];
    _activeTimelineId = 'gg_id';
    _selectedTimelineIds.add('gg_id');

    _editFocusNode.addListener(() {
      if (!_editFocusNode.hasFocus && _editingNodeId != null) {
        _commitInlineEdit();
      }
    });
  }

  @override
  void dispose() {
    _editController.dispose();
    _editFocusNode.dispose();
    _timelineFocusNode.dispose();
    super.dispose();
  }

  // ==========================================
  // KEYBOARD EVENT HANDLING
  // ==========================================
  KeyEventResult _handleTimelineKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.delete || event.logicalKey == LogicalKeyboardKey.backspace) {
        setState(() {
          _timelineNodes.removeWhere((n) => _selectedTimelineIds.contains(n.id));
          _selectedTimelineIds.clear();
        });
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  // ==========================================
  // INLINE EDITING LOGIC
  // ==========================================
  void _startInlineEdit(String nodeId, String currentTitle) {
    setState(() {
      _editingNodeId = nodeId;
      _editController.text = currentTitle;
    });
    Future.delayed(const Duration(milliseconds: 50), () {
      _editFocusNode.requestFocus();
      _editController.selection = TextSelection(baseOffset: 0, extentOffset: _editController.text.length);
    });
  }

  void _commitInlineEdit() {
    if (_editingNodeId == null) return;
    final newTitle = _editController.text.trim();

    setState(() {
      if (newTitle.isNotEmpty) {
        for (var lib in _libraries) if (lib.id == _editingNodeId) lib.title = newTitle;
        for (var pl in _playlists) if (pl.id == _editingNodeId) pl.title = newTitle;
        for (var t in _timelineNodes) if (t.id == _editingNodeId) t.title = newTitle;
      }
      _editingNodeId = null;
    });
  }

  // ==========================================
  // TIMELINE CONTEXT & ADD MENUS
  // ==========================================
  void _showTimelineAddMenu() async {
    if (_activeSidebarId == null) return;

    final RenderBox renderBox = _timelineAddButtonKey.currentContext!.findRenderObject() as RenderBox;
    final offset = renderBox.localToGlobal(Offset.zero);

    final result = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(offset.dx, offset.dy + renderBox.size.height + 8, offset.dx + 200, 0),
      color: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Colors.white10)),
      elevation: 8,
      items: [
        _buildPopupItem('new_header', 'New Header'),
        _buildPopupItem('new_placeholder', 'New Placeholder'),
      ],
    );

    if (result == null) return;

    if (result == 'new_header') {
      final newNode = TimelineNode(id: _uuid.v4(), collectionId: _activeSidebarId!, title: 'New Header', type: TimelineItemType.header, color: const Color(0xFF6B5846));
      setState(() => _timelineNodes.add(newNode));
      _startInlineEdit(newNode.id, newNode.title);
    } else if (result == 'new_placeholder') {
      final newNode = TimelineNode(id: _uuid.v4(), collectionId: _activeSidebarId!, title: 'New Placeholder', type: TimelineItemType.placeholder);
      setState(() => _timelineNodes.add(newNode));
    }
  }

  void _showTimelineContextMenu(TimelineNode node, Offset position) async {
    setState(() {
      _activeTimelineId = node.id;
      if (!_selectedTimelineIds.contains(node.id)) {
        _selectedTimelineIds.clear();
        _selectedTimelineIds.add(node.id);
      }
    });

    List<PopupMenuEntry<String>> menuItems = [];

    if (node.type == TimelineItemType.header) {
      menuItems = [
        _buildPopupItem('rename', 'Rename'),
        _buildPopupItem('delete', 'Delete'),
      ];
    } else {
      menuItems = [
        _buildPopupItem('hide', node.isHidden ? 'Unhide Item' : 'Hide Item'),
        _buildPopupItem('add_to', 'Add to', isFlyout: true),
        _buildPopupItem('arrangement', 'Arrangement', isFlyout: true),
        _buildPopupItem('destination', 'Destination', isFlyout: true),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('edit', 'Edit'),
        _buildPopupItem('resize', 'Resize', isFlyout: true),
        _buildPopupItem('reflow', 'Reflow'),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('copy', 'Copy', icon: Icons.copy_rounded),
        _buildPopupItem('paste', 'Paste', icon: Icons.paste_rounded, isEnabled: false),
        _buildPopupItem('duplicate', 'Duplicate', icon: Icons.control_point_duplicate_rounded),
        _buildPopupItem('delete', 'Delete'),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('show_in_library', 'Show in Library'),
        _buildPopupItem('export_bundle', 'Export as Bundle...'),
        _buildPopupItem('export_images', 'Export as Images...'),
      ];
    }

    final result = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(position.dx, position.dy, position.dx + 250, 0),
      color: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Colors.white10)),
      elevation: 8,
      items: menuItems,
    );

    if (result == null) return;

    if (['add_to', 'arrangement', 'destination', 'resize'].contains(result)) {
      _showTimelineFlyoutMenu(result, position, node);
      return;
    }

    switch (result) {
      case 'rename':
        _startInlineEdit(node.id, node.title);
        break;
      case 'hide':
        setState(() {
          for (var n in _timelineNodes) {
            if (_selectedTimelineIds.contains(n.id)) n.isHidden = !n.isHidden;
          }
        });
        break;
      case 'duplicate':
        setState(() {
          final globalIndex = _timelineNodes.indexWhere((n) => n.id == node.id);
          if (globalIndex != -1) {
            final clone = TimelineNode(
              id: _uuid.v4(), title: '${node.title} Copy', type: node.type,
              color: node.color, libraryName: node.libraryName, isHidden: node.isHidden,
              collectionId: node.collectionId,
            );
            _timelineNodes.insert(globalIndex + 1, clone);
          }
        });
        break;
      case 'delete':
        setState(() {
          _timelineNodes.removeWhere((n) => _selectedTimelineIds.contains(n.id));
          _selectedTimelineIds.clear();
        });
        break;
    }
  }

  void _showTimelineFlyoutMenu(String action, Offset parentPosition, TimelineNode sourceNode) async {
    List<PopupMenuEntry<String>> items = [];

    if (action == 'add_to') {
      items = _playlists.where((p) => p.type == SidebarItemType.playlist)
          .map((p) => _buildPopupItem(p.id, p.title)).toList();
    } else if (action == 'arrangement') {
      items = [_buildPopupItem('master', 'Master'), _buildPopupItem('youth', 'Youth Edit')];
    } else if (action == 'destination') {
      items = [_buildPopupItem('pres', 'Presentation'), _buildPopupItem('ann', 'Announcements'), _buildPopupItem('stage', 'Stage Only')];
    } else if (action == 'resize') {
      items = [_buildPopupItem('1080', '1920x1080'), _buildPopupItem('720', '1280x720')];
    }

    final targetId = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(parentPosition.dx + 220, parentPosition.dy - 20, parentPosition.dx + 450, 0),
      color: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Colors.white10)),
      elevation: 8,
      items: items,
    );

    if (targetId != null && action == 'add_to') {
      setState(() {
        final clone = TimelineNode(
          id: _uuid.v4(), title: sourceNode.title, type: sourceNode.type,
          color: sourceNode.color, libraryName: sourceNode.libraryName, isHidden: sourceNode.isHidden,
          collectionId: targetId,
        );
        _timelineNodes.add(clone);
      });
    }
  }

  // ==========================================
  // SIDEBAR CONTEXT MENUS
  // ==========================================
  void _showSidebarContextMenu(SidebarNode node, Offset position) async {
    setState(() => _activeSidebarId = node.id);

    List<PopupMenuEntry<String>> menuItems = [];

    if (node.type == SidebarItemType.library) {
      menuItems = [
        _buildPopupItem('rename', 'Rename'),
        _buildPopupItem('delete', 'Delete'),
      ];
    } else if (node.type == SidebarItemType.playlist) {
      menuItems = [
        _buildPopupItem('rename', 'Rename'),
        _buildPopupItem('save_template', 'Save As Playlist Template...'),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('export', 'Export'),
        _buildPopupItem('print', 'Print', isEnabled: false),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('duplicate', 'Duplicate', icon: Icons.control_point_duplicate_rounded),
        _buildPopupItem('delete', 'Delete'),
      ];
    } else if (node.type == SidebarItemType.folder) {
      menuItems = [
        _buildPopupItem('rename', 'Rename'),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('export', 'Export'),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('duplicate', 'Duplicate', icon: Icons.control_point_duplicate_rounded),
        _buildPopupItem('delete', 'Delete'),
      ];
    }

    final result = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(position.dx, position.dy, position.dx + 200, 0),
      color: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Colors.white10)),
      elevation: 8,
      items: menuItems,
    );

    if (result == null) return;

    switch (result) {
      case 'rename':
        _startInlineEdit(node.id, node.title);
        break;
      case 'delete':
        if (node.type == SidebarItemType.library) {
          _showDeleteConfirmationDialog(node);
        } else {
          setState(() {
            if (node.type == SidebarItemType.folder) _playlists.removeWhere((n) => n.parentId == node.id);
            _playlists.removeWhere((n) => n.id == node.id);
          });
        }
        break;
      case 'duplicate':
        setState(() {
          final copyId = _uuid.v4();
          final copy = SidebarNode(id: copyId, title: '${node.title} Copy', type: node.type, parentId: node.parentId);
          _playlists.add(copy);

          if (node.type == SidebarItemType.folder) {
            final children = _playlists.where((p) => p.parentId == node.id).toList();
            for (var child in children) {
              _playlists.add(SidebarNode(id: _uuid.v4(), title: '${child.title} Copy', type: child.type, parentId: copyId));
            }
          }
        });
        break;
    }
  }

  void _showDeleteConfirmationDialog(SidebarNode node) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumenColors.surfaceElevatedDark,
        title: const Text('Delete Library?', style: TextStyle(color: Colors.white, fontSize: 16)),
        content: Text('Are you sure you want to delete "${node.title}"? This will permanently delete all presentations inside it from your hard drive.', style: const TextStyle(color: Colors.white70, fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: LumenColors.danger),
            onPressed: () {
              setState(() => _libraries.removeWhere((n) => n.id == node.id));
              Navigator.pop(context);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _buildPopupItem(String value, String text, {IconData? icon, String? shortcut, bool isFlyout = false, bool isEnabled = true}) {
    return PopupMenuItem<String>(
      value: value,
      height: 32,
      enabled: isEnabled,
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: isEnabled ? Colors.white70 : Colors.white38, size: 16),
            const SizedBox(width: 8),
          ],
          Expanded(child: Text(text, style: TextStyle(color: isEnabled ? Colors.white : Colors.white38, fontSize: 13))),
          if (shortcut != null) Text(shortcut, style: const TextStyle(color: Colors.white38, fontSize: 12)),
          if (isFlyout) const Icon(Icons.arrow_right_rounded, color: Colors.white54, size: 18),
        ],
      ),
    );
  }

  // ==========================================
  // MASTER ADD MENU ACTIONS & DIALOGS
  // ==========================================
  void _showMasterAddMenu() async {
    final RenderBox renderBox = _addButtonKey.currentContext!.findRenderObject() as RenderBox;
    final offset = renderBox.localToGlobal(Offset.zero);

    final result = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(offset.dx, offset.dy + renderBox.size.height + 8, offset.dx + 200, 0),
      color: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Colors.white10)),
      elevation: 8,
      items: [
        _buildPopupItem('new_library', 'New Library'),
        _buildPopupItem('new_presentation', 'New Presentation', shortcut: '⌘N'),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('new_playlist', 'New Playlist'),
        _buildPopupItem('new_template', 'New Playlist from Template', isFlyout: true),
        _buildPopupItem('new_folder', 'New Playlist Folder'),
        const PopupMenuDivider(height: 1),
        _buildPopupItem('pco_service', 'Planning Center Service...'),
      ],
    );

    if (result == null) return;

    switch (result) {
      case 'new_library':
        final newNode = SidebarNode(id: _uuid.v4(), title: 'New Library', type: SidebarItemType.library);
        setState(() => _libraries.add(newNode));
        _startInlineEdit(newNode.id, newNode.title);
        break;
      case 'new_presentation':
        _showNewPresentationDialog();
        break;
      case 'new_playlist':
        final newNode = SidebarNode(id: _uuid.v4(), title: 'New Playlist', type: SidebarItemType.playlist);
        setState(() => _playlists.add(newNode));
        _startInlineEdit(newNode.id, newNode.title);
        break;
      case 'new_folder':
        final newNode = SidebarNode(id: _uuid.v4(), title: 'New Folder', type: SidebarItemType.folder);
        setState(() => _playlists.add(newNode));
        _startInlineEdit(newNode.id, newNode.title);
        break;
      case 'new_template':
        _showTemplateDialog();
        break;
      case 'pco_service':
        _showPcoIntegrationDialog();
        break;
    }
  }

  void _showNewPresentationDialog() {
    String selectedLibrary = _libraries.isNotEmpty ? _libraries.first.title : 'Default';
    String selectedTheme = 'Default Audience Theme';
    String selectedSize = '1080p (1920x1080)';
    final TextEditingController fileNameController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: LumenColors.surfaceElevatedDark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8), side: const BorderSide(color: Colors.white10)),
              title: const Text('New Presentation', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: fileNameController,
                      autofocus: true,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: 'File Name', labelStyle: const TextStyle(color: Colors.white54),
                        filled: true, fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildDialogDropdown('Theme', selectedTheme, ['Default Audience Theme', 'Lower Third Stream', 'Sermon Notes'], (v) => setDialogState(() => selectedTheme = v!)),
                    const SizedBox(height: 12),
                    _buildDialogDropdown('Size', selectedSize, ['1080p (1920x1080)', '4K (3840x2160)', '720p (1280x720)'], (v) => setDialogState(() => selectedSize = v!)),
                    const SizedBox(height: 12),
                    _buildDialogDropdown('Destination Library', selectedLibrary, _libraries.map((l) => l.title).toList(), (v) => setDialogState(() => selectedLibrary = v!)),
                  ],
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: LumenColors.accentBlue),
                  onPressed: () {
                    final targetLibId = _libraries.firstWhere((l) => l.title == selectedLibrary, orElse: () => _libraries.first).id;
                    final newNode = TimelineNode(
                      id: _uuid.v4(),
                      collectionId: targetLibId,
                      title: fileNameController.text.isNotEmpty ? fileNameController.text : 'New Presentation',
                      type: TimelineItemType.presentation,
                      libraryName: selectedLibrary,
                    );
                    setState(() => _timelineNodes.add(newNode));
                    Navigator.pop(context);
                  },
                  child: const Text('New', style: TextStyle(color: Colors.white)),
                ),
              ],
            );
          }
      ),
    );
  }

  void _showTemplateDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumenColors.surfaceElevatedDark,
        title: const Text('Select Playlist Template', style: TextStyle(color: Colors.white, fontSize: 16)),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: ['Standard Sunday Service', 'Youth Night (Minimal)', 'Special Event'].map((template) {
              return ListTile(
                title: Text(template, style: const TextStyle(color: Colors.white, fontSize: 14)),
                trailing: const Icon(Icons.add_circle_outline, color: LumenColors.accentBlue, size: 18),
                onTap: () {
                  final newNode = SidebarNode(id: _uuid.v4(), title: template, type: SidebarItemType.playlist);
                  setState(() => _playlists.add(newNode));
                  Navigator.pop(context);
                },
              );
            }).toList(),
          ),
        ),
      ),
    );
  }

  void _showPcoIntegrationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumenColors.surfaceElevatedDark,
        title: Row(
          children: const [
            Icon(Icons.calendar_month_rounded, color: Colors.greenAccent),
            SizedBox(width: 8),
            Text('Planning Center Online', style: TextStyle(color: Colors.white, fontSize: 16)),
          ],
        ),
        content: SizedBox(
          width: 350,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Connecting to API and fetching upcoming plans...', style: TextStyle(color: Colors.white70, fontSize: 13)),
              const SizedBox(height: 16),
              ListTile(
                tileColor: Colors.black26,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                title: const Text('Sunday Morning Service', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                subtitle: const Text('August 2, 2026', style: TextStyle(color: Colors.white54)),
                trailing: const Icon(Icons.download_rounded, color: LumenColors.accentBlue),
                onTap: () {
                  final newNode = SidebarNode(id: _uuid.v4(), title: 'Sunday Morning - Aug 2', type: SidebarItemType.playlist);
                  setState(() => _playlists.add(newNode));
                  Navigator.pop(context);
                },
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDialogDropdown(String label, String value, List<String> items, ValueChanged<String?> onChanged) {
    if (!items.contains(value) && items.isNotEmpty) value = items.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white10)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true, dropdownColor: LumenColors.surfaceElevatedDark,
              value: items.isEmpty ? null : value,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              items: items.map((i) => DropdownMenuItem(value: i, child: Text(i))).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // WIDGET BUILD LOGIC
  // ==========================================
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 260,
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E1E),
        border: Border(right: BorderSide(color: Colors.white10, width: 1)),
      ),
      child: LayoutBuilder(
          builder: (context, constraints) {
            final safeTopHeight = _topPanelHeight.clamp(120.0, constraints.maxHeight - 120.0);

            return Column(
              children: [
                SizedBox(height: safeTopHeight, child: _buildLibraryHub()),

                MouseRegion(
                  cursor: SystemMouseCursors.resizeUpDown,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (details) => setState(() => _topPanelHeight += details.delta.dy),
                    child: Container(
                      height: 8, color: Colors.transparent, alignment: Alignment.center,
                      child: Container(height: 2, color: Colors.white10),
                    ),
                  ),
                ),

                // 🚨 ROUTING ENGINE
                Expanded(child: _buildPlaylistTimeline()),
                _buildFilterBar(),
              ],
            );
          }
      ),
    );
  }

  Widget _buildLibraryHub() {
    return ListView(
      padding: const EdgeInsets.only(top: 8),
      children: [
        _buildMasterHeader(),
        ..._libraries.map((node) => _buildDynamicSidebarNode(node, indent: 16)),

        const SizedBox(height: 12),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('PLAYLIST', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
              Icon(Icons.keyboard_arrow_up_rounded, color: Colors.white54, size: 16),
            ],
          ),
        ),

        ..._buildPlaylistTree(),
      ],
    );
  }

  List<Widget> _buildPlaylistTree() {
    List<Widget> widgets = [];
    final topLevelNodes = _playlists.where((p) => p.parentId == null).toList();

    for (var node in topLevelNodes) {
      if (node.type == SidebarItemType.folder) {
        widgets.add(_buildDragTargetFolder(node));
        if (node.isExpanded) {
          final children = _playlists.where((p) => p.parentId == node.id).toList();
          for (var child in children) {
            widgets.add(_buildDraggableNode(child, indent: 36));
          }
        }
      } else {
        widgets.add(_buildDraggableNode(node, indent: 16));
      }
    }
    return widgets;
  }

  Widget _buildDragTargetFolder(SidebarNode folderNode) {
    return DragTarget<SidebarNode>(
      onWillAccept: (incomingNode) {
        return incomingNode != null && incomingNode.type == SidebarItemType.playlist && incomingNode.parentId != folderNode.id;
      },
      onAccept: (incomingNode) {
        setState(() {
          incomingNode.parentId = folderNode.id;
          folderNode.isExpanded = true;
        });
      },
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        return Container(
          color: isHovered ? LumenColors.accentBlue.withOpacity(0.3) : Colors.transparent,
          child: _buildDynamicSidebarNode(folderNode, indent: 16),
        );
      },
    );
  }

  Widget _buildDraggableNode(SidebarNode node, {required double indent}) {
    return Draggable<SidebarNode>(
      data: node,
      feedback: Material(
        color: Colors.transparent,
        child: Opacity(
          opacity: 0.8,
          child: SizedBox(width: 260, child: _buildDynamicSidebarNode(node, indent: 0, isGhost: true)),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.3,
        child: _buildDynamicSidebarNode(node, indent: indent),
      ),
      child: _buildDynamicSidebarNode(node, indent: indent),
    );
  }

  Widget _buildDynamicSidebarNode(SidebarNode node, {required double indent, bool isGhost = false}) {
    final isEditing = _editingNodeId == node.id && !isGhost;
    final isActive = _activeSidebarId == node.id && !isGhost;

    Widget iconWidget;
    if (node.type == SidebarItemType.library) {
      iconWidget = _buildProIcon(Colors.orange, Icons.view_carousel_rounded);
    } else if (node.type == SidebarItemType.folder) {
      iconWidget = Icon(Icons.folder, color: Colors.white.withOpacity(0.9), size: 16);
    } else {
      iconWidget = _buildProIcon(Colors.lightBlue, Icons.receipt_long_rounded);
    }

    if (isEditing) {
      return Container(
        color: LumenColors.accentBlue,
        padding: EdgeInsets.only(left: indent, right: 16, top: 2, bottom: 2),
        height: 28, // Fix layout jump
        child: Row(
          children: [
            iconWidget,
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _editController,
                focusNode: _editFocusNode,
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
                onSubmitted: (_) => _commitInlineEdit(),
              ),
            ),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        setState(() {
          _activeSidebarId = node.id;
          if (node.type == SidebarItemType.folder) {
            node.isExpanded = !node.isExpanded;
          }
        });
      },
      onSecondaryTapDown: (details) => _rightClickPosition = details.globalPosition,
      onSecondaryTap: () {
        if (_rightClickPosition != null) _showSidebarContextMenu(node, _rightClickPosition!);
      },
      child: Container(
        height: 28, // Consistent height
        color: isActive ? LumenColors.accentBlue : Colors.transparent,
        padding: EdgeInsets.only(left: node.type == SidebarItemType.folder ? indent - 16 : indent, right: 16),
        child: Row(
          children: [
            if (node.type == SidebarItemType.folder) ...[
              Icon(node.isExpanded ? Icons.keyboard_arrow_down_rounded : Icons.keyboard_arrow_right_rounded, color: Colors.white54, size: 16),
            ],
            iconWidget,
            const SizedBox(width: 10),
            Expanded(
              child: Text(node.title, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: isActive ? FontWeight.w600 : FontWeight.w500)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMasterHeader() {
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 12, top: 8, bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('LIBRARY', style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
          Row(
            children: [
              InkWell(
                key: _addButtonKey,
                onTap: _showMasterAddMenu,
                borderRadius: BorderRadius.circular(4),
                child: const Padding(padding: EdgeInsets.all(4.0), child: Icon(Icons.add, color: Colors.white54, size: 18)),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_up_rounded, color: Colors.white54, size: 16),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RUN-OF-SHOW TIMELINE (ROUTING ENGINE)
  // ==========================================
  Widget _buildPlaylistTimeline() {
    if (_activeSidebarId == null) return const SizedBox.shrink();

    final activeNode = [..._libraries, ..._playlists].firstWhere((n) => n.id == _activeSidebarId, orElse: () => _playlists.first);

    if (activeNode.type == SidebarItemType.folder) {
      return Container(
        decoration: const BoxDecoration(color: LumenColors.surfaceDark),
        child: const Center(
          child: Text('Select a playlist to view contents', style: TextStyle(color: Colors.white38, fontSize: 13)),
        ),
      );
    }

    List<TimelineNode> currentNodes = _timelineNodes.where((n) => n.collectionId == _activeSidebarId).toList();

    if (activeNode.type == SidebarItemType.library) {
      currentNodes.sort((a, b) => a.title.compareTo(b.title));
    }

    return Focus(
      focusNode: _timelineFocusNode,
      onKeyEvent: _handleTimelineKeyEvent,
      child: Container(
        decoration: const BoxDecoration(color: LumenColors.surfaceDark),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: const Color(0xFF222222),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${currentNodes.length} ITEMS', style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold)),
                  InkWell(
                    key: _timelineAddButtonKey,
                    onTap: activeNode.type == SidebarItemType.library ? _showNewPresentationDialog : _showTimelineAddMenu,
                    borderRadius: BorderRadius.circular(4),
                    child: const Padding(padding: EdgeInsets.all(2.0), child: Icon(Icons.add, color: Colors.white54, size: 16)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: activeNode.type == SidebarItemType.library
                  ? ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: currentNodes.length,
                itemBuilder: (context, index) => _buildDynamicTimelineNode(currentNodes[index]),
              )
                  : ListView.builder(
                padding: EdgeInsets.zero,
                itemCount: currentNodes.length,
                itemBuilder: (context, index) {
                  final node = currentNodes[index];
                  return DragTarget<String>(
                    onWillAccept: (draggedId) {
                      setState(() => _hoveredDropIndex = index);
                      return draggedId != null && draggedId != node.id;
                    },
                    onLeave: (_) => setState(() => _hoveredDropIndex = null),
                    onAccept: (draggedId) {
                      setState(() {
                        final draggedGlobalIndex = _timelineNodes.indexWhere((n) => n.id == draggedId);
                        if (draggedGlobalIndex != -1) {
                          final draggedNode = _timelineNodes.removeAt(draggedGlobalIndex);
                          final dropGlobalIndex = _timelineNodes.indexWhere((n) => n.id == node.id);
                          _timelineNodes.insert(dropGlobalIndex != -1 ? dropGlobalIndex : _timelineNodes.length, draggedNode);
                        }
                        _hoveredDropIndex = null;
                      });
                    },
                    builder: (context, candidateData, rejectedData) {
                      return Column(
                        children: [
                          if (_hoveredDropIndex == index)
                            Container(height: 2, color: LumenColors.accentBlue, width: double.infinity),
                          Draggable<String>(
                            data: node.id,
                            feedback: Material(color: Colors.transparent, child: Opacity(opacity: 0.8, child: SizedBox(width: 260, child: _buildDynamicTimelineNode(node)))),
                            childWhenDragging: Opacity(opacity: 0.3, child: _buildDynamicTimelineNode(node)),
                            child: _buildDynamicTimelineNode(node),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDynamicTimelineNode(TimelineNode node) {
    final isEditing = _editingNodeId == node.id;
    final isActive = _selectedTimelineIds.contains(node.id) || _activeTimelineId == node.id;
    final opacity = node.isHidden ? 0.4 : 1.0;

    if (node.type == TimelineItemType.header) {
      if (isEditing) {
        return Container(
          color: node.color,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          height: 28, // Fix layout jump
          child: TextField(
            controller: _editController,
            focusNode: _editFocusNode,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
            decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
            onSubmitted: (_) => _commitInlineEdit(),
          ),
        );
      }
      return GestureDetector(
        onSecondaryTapDown: (details) => _rightClickPosition = details.globalPosition,
        onSecondaryTap: () {
          if (_rightClickPosition != null) {
            _showTimelineContextMenu(node, _rightClickPosition!);
          }
        },
        child: Container(
          height: 28,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          color: node.color,
          child: Text(node.title, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
        ),
      );
    }

    // Presentation or Placeholder
    IconData icon = node.type == TimelineItemType.placeholder ? Icons.crop_din_rounded : Icons.amp_stories_rounded;
    if (node.title.contains('Music') || node.title == 'Good Grace' || node.title == 'Way Maker' || node.title == 'Another In The Fire' || node.title == 'Nothing Else') {
      icon = Icons.music_note_rounded;
    } else if (node.title == 'Sample Presentation' || node.title == 'Default Template Presentation') {
      icon = Icons.slideshow_rounded;
    } else if (node.title.contains('John')) {
      icon = Icons.menu_book_rounded;
    } else if (node.title == 'Countdown') {
      icon = Icons.timer_rounded;
    }

    return GestureDetector(
      onTap: () {
        _timelineFocusNode.requestFocus();
        setState(() {
          _activeTimelineId = node.id;
          if (!HardwareKeyboard.instance.isShiftPressed) _selectedTimelineIds.clear();
          _selectedTimelineIds.add(node.id);
        });
      },
      onSecondaryTapDown: (details) => _rightClickPosition = details.globalPosition,
      onSecondaryTap: () {
        if (_rightClickPosition != null) {
          _showTimelineContextMenu(node, _rightClickPosition!);
        }
      },
      child: Opacity(
        opacity: opacity,
        child: Container(
          color: isActive ? Colors.white.withOpacity(0.15) : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              if (node.hasWarning) ...[const Icon(Icons.warning_amber_rounded, color: LumenColors.accentAmber, size: 14), const SizedBox(width: 6)],
              Icon(icon, size: 16, color: isActive ? Colors.white : Colors.white54),
              const SizedBox(width: 8),
              Expanded(
                  child: Text(
                      node.title,
                      style: TextStyle(color: isActive ? Colors.white : Colors.white70, fontSize: 13, fontWeight: isActive ? FontWeight.w600 : FontWeight.normal),
                      overflow: TextOverflow.ellipsis
                  )
              ),
              if (node.libraryName.isNotEmpty) Text(node.libraryName, style: const TextStyle(color: Colors.white38, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProIcon(Color bgColor, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(4)),
      child: Icon(icon, color: Colors.white, size: 14),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(color: Color(0xFF1E1E1E), border: Border(top: BorderSide(color: Colors.white10, width: 1))),
      child: Row(
        children: const [
          Icon(Icons.filter_list_rounded, color: Colors.white54, size: 16),
          SizedBox(width: 8),
          Text('Filter', style: TextStyle(color: Colors.white38, fontSize: 12)),
        ],
      ),
    );
  }
}
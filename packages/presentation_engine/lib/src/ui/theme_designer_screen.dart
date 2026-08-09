import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lumen_design/lumen_design.dart';
import 'package:rendering_engine/rendering_engine.dart';

// =============================================================================
// SECTION 1: DATA MODELS
// =============================================================================

enum NodeType { text, media, shape }

enum FillType { solid, linearGradient, radialGradient }

class GradientStop {
  final double position; // 0.0 to 1.0
  final int color;
  GradientStop({required this.position, required this.color});
  GradientStop copyWith({double? position, int? color}) =>
      GradientStop(position: position ?? this.position, color: color ?? this.color);
}

class NodeFill {
  final FillType type;
  final int solidColor;
  final List<GradientStop> gradientStops;
  final double gradientAngle; // degrees, 0 = top-to-bottom
  const NodeFill({
    this.type = FillType.solid,
    this.solidColor = 0xFF1976D2,
    this.gradientStops = const [],
    this.gradientAngle = 90.0,
  });
  NodeFill copyWith({FillType? type, int? solidColor, List<GradientStop>? gradientStops, double? gradientAngle}) =>
      NodeFill(
        type: type ?? this.type,
        solidColor: solidColor ?? this.solidColor,
        gradientStops: gradientStops ?? this.gradientStops,
        gradientAngle: gradientAngle ?? this.gradientAngle,
      );
}

class DesignNode {
  final String id;
  final NodeType type;
  String name;
  double x;
  double y;
  double width;
  double height;
  double rotation;
  double opacity;
  double cornerRadius;
  bool isLocked;
  bool isVisible;
  TypographyConfig? typography;
  String? mediaPath;
  NodeFill fill;
  int strokeColor;
  double strokeWidth;
  String strokePosition; // 'Inside', 'Center', 'Outside'
  double shadowBlur;
  double shadowOffsetX;
  double shadowOffsetY;
  double shadowSpread;
  int shadowColor;
  bool hasShadowEffect;

  DesignNode({
    required this.id,
    required this.type,
    required this.name,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0.0,
    this.opacity = 1.0,
    this.cornerRadius = 0.0,
    this.isLocked = false,
    this.isVisible = true,
    this.typography,
    this.mediaPath,
    NodeFill? fill,
    this.strokeColor = 0xFFFFFFFF,
    this.strokeWidth = 0.0,
    this.strokePosition = 'Outside',
    this.shadowBlur = 10.0,
    this.shadowOffsetX = 0.0,
    this.shadowOffsetY = 4.0,
    this.shadowSpread = 0.0,
    this.shadowColor = 0x80000000,
    this.hasShadowEffect = false,
  }) : fill = fill ?? NodeFill(solidColor: type == NodeType.shape ? 0xFF1E40AF : 0x00000000);
}

// =============================================================================
// SECTION 2: STATE PROVIDERS
// =============================================================================

final editingThemeProvider = StateProvider<PresentationTheme>((ref) {
  return PresentationTheme(
    id: 'draft_theme',
    name: 'New Theme',
    category: 'worship',
    canvasBackgroundColor: 0xFF000000,
    layers: [],
  );
});

final canvasNodesProvider = StateProvider<List<DesignNode>>((ref) {
  return [
    DesignNode(
      id: 'main_text',
      type: NodeType.text,
      name: 'Main Lyrics',
      x: 96.0,
      y: 756.0,
      width: 1728.0,
      height: 270.0,
      typography: const TypographyConfig(
        fontFamily: 'Roboto',
        fontColor: 0xFFFFFFFF,
        maxSize: 80.0,
        minSize: 24.0,
        hasStroke: true,
        hasShadow: true,
        shadowBlur: 15.0,
        shadowOffset: 4.0,
      ),
    ),
  ];
});

final selectedNodeIdsProvider = StateProvider<Set<String>>((ref) => {'main_text'});
final canvasScaleProvider = StateProvider<double>((ref) => 1.0);

// Which inspector section is expanded
final _inspectorSectionsProvider = StateProvider<Set<String>>((ref) => {
  'position', 'dimensions', 'appearance', 'typography', 'fill', 'stroke', 'shadow'
});

// =============================================================================
// SECTION 3: MAIN SCREEN WIDGET
// =============================================================================

class ThemeDesignerScreen extends ConsumerStatefulWidget {
  final String previewText;
  const ThemeDesignerScreen({
    super.key,
    this.previewText = "Amazing grace, how sweet the sound\nThat saved a wretch like me",
  });

  @override
  ConsumerState<ThemeDesignerScreen> createState() => _ThemeDesignerScreenState();
}

class _ThemeDesignerScreenState extends ConsumerState<ThemeDesignerScreen> {
  final TransformationController _transformationController = TransformationController();
  static const double _canvasW = 1920.0;
  static const double _canvasH = 1080.0;
  late final List<String> _allFonts;

  @override
  void initState() {
    super.initState();
    _allFonts = GoogleFonts.asMap().keys.toList()..sort();
  }

  @override
  void dispose() {
    _transformationController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // NODE MUTATION HELPERS
  // ---------------------------------------------------------------------------

  void _spawnNode(NodeType type) {
    final nodes = ref.read(canvasNodesProvider);
    final id = '${type.name}_${DateTime.now().millisecondsSinceEpoch}';
    final defaults = <NodeType, Map<String, dynamic>>{
      NodeType.text:  {'w': 960.0, 'h': 200.0},
      NodeType.media: {'w': 640.0, 'h': 360.0},
      NodeType.shape: {'w': 400.0, 'h': 120.0},
    };
    final d = defaults[type]!;
    final newNode = DesignNode(
      id: id, type: type,
      name: type == NodeType.text ? 'Text Layer' : type == NodeType.media ? 'Media Layer' : 'Shape',
      x: (_canvasW - (d['w'] as double)) / 2,
      y: (_canvasH - (d['h'] as double)) / 2,
      width: d['w'] as double,
      height: d['h'] as double,
      typography: type == NodeType.text ? const TypographyConfig(
        fontFamily: 'Roboto', fontColor: 0xFFFFFFFF,
        maxSize: 80.0, minSize: 24.0, hasStroke: true, hasShadow: true,
        shadowBlur: 15.0, shadowOffset: 4.0,
      ) : null,
    );
    ref.read(canvasNodesProvider.notifier).state = [newNode, ...nodes];
    ref.read(selectedNodeIdsProvider.notifier).state = {id};
  }

  void _duplicateNode(String id) {
    final nodes = ref.read(canvasNodesProvider);
    final source = nodes.where((n) => n.id == id).firstOrNull;
    if (source == null) return;
    final newId = '${source.type.name}_${DateTime.now().millisecondsSinceEpoch}';
    final copy = DesignNode(
      id: newId, type: source.type, name: '${source.name} copy',
      x: source.x + 20, y: source.y + 20,
      width: source.width, height: source.height,
      rotation: source.rotation, opacity: source.opacity,
      cornerRadius: source.cornerRadius, isLocked: false, isVisible: true,
      typography: source.typography, mediaPath: source.mediaPath,
      fill: source.fill,
      strokeColor: source.strokeColor, strokeWidth: source.strokeWidth,
      strokePosition: source.strokePosition,
      shadowBlur: source.shadowBlur, shadowOffsetX: source.shadowOffsetX,
      shadowOffsetY: source.shadowOffsetY, shadowSpread: source.shadowSpread,
      shadowColor: source.shadowColor, hasShadowEffect: source.hasShadowEffect,
    );
    final idx = nodes.indexWhere((n) => n.id == id);
    final list = List<DesignNode>.from(nodes);
    list.insert(idx, copy);
    ref.read(canvasNodesProvider.notifier).state = list;
    ref.read(selectedNodeIdsProvider.notifier).state = {newId};
  }

  void _deleteNode(String id) {
    final nodes = ref.read(canvasNodesProvider);
    ref.read(canvasNodesProvider.notifier).state = nodes.where((n) => n.id != id).toList();
    ref.read(selectedNodeIdsProvider.notifier).state = {};
  }

  void _alignNode(String id, String alignment) {
    final nodes = ref.read(canvasNodesProvider);
    final index = nodes.indexWhere((n) => n.id == id);
    if (index == -1) return;
    final node = nodes[index];
    if (node.isLocked) return;
    switch (alignment) {
      case 'left':     node.x = 0; break;
      case 'center_h': node.x = (_canvasW - node.width) / 2; break;
      case 'right':    node.x = _canvasW - node.width; break;
      case 'top':      node.y = 0; break;
      case 'center_v': node.y = (_canvasH - node.height) / 2; break;
      case 'bottom':   node.y = _canvasH - node.height; break;
    }
    ref.read(canvasNodesProvider.notifier).state = [...nodes];
  }

  void _translateGroup(double dx, double dy) {
    final ids = ref.read(selectedNodeIdsProvider);
    final nodes = ref.read(canvasNodesProvider);
    bool changed = false;
    for (final node in nodes) {
      if (ids.contains(node.id) && !node.isLocked) {
        node.x += dx; node.y += dy; changed = true;
      }
    }
    if (changed) ref.read(canvasNodesProvider.notifier).state = [...nodes];
  }

  void _applyBounds(String id, double x, double y, double w, double h) {
    final nodes = ref.read(canvasNodesProvider);
    final idx = nodes.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    final node = nodes[idx];
    if (node.isLocked) return;
    node.x = x; node.y = y;
    node.width = w < 20 ? 20 : w;
    node.height = h < 20 ? 20 : h;
    ref.read(canvasNodesProvider.notifier).state = [...nodes];
  }

  void _updateAppearance(String id, {
    double? opacity, double? cornerRadius, double? rotation,
    NodeFill? fill, int? strokeColor, double? strokeWidth, String? strokePosition,
    bool? hasShadowEffect, double? shadowBlur, double? shadowOffsetX,
    double? shadowOffsetY, double? shadowSpread, int? shadowColor,
  }) {
    final nodes = ref.read(canvasNodesProvider);
    final idx = nodes.indexWhere((n) => n.id == id);
    if (idx == -1) return;
    final n = nodes[idx];
    if (opacity != null)         n.opacity = opacity.clamp(0.0, 1.0);
    if (cornerRadius != null)    n.cornerRadius = cornerRadius.clamp(0.0, 960.0);
    if (rotation != null)        n.rotation = rotation;
    if (fill != null)            n.fill = fill;
    if (strokeColor != null)     n.strokeColor = strokeColor;
    if (strokeWidth != null)     n.strokeWidth = strokeWidth.clamp(0.0, 100.0);
    if (strokePosition != null)  n.strokePosition = strokePosition;
    if (hasShadowEffect != null) n.hasShadowEffect = hasShadowEffect;
    if (shadowBlur != null)      n.shadowBlur = shadowBlur.clamp(0.0, 100.0);
    if (shadowOffsetX != null)   n.shadowOffsetX = shadowOffsetX;
    if (shadowOffsetY != null)   n.shadowOffsetY = shadowOffsetY;
    if (shadowSpread != null)    n.shadowSpread = shadowSpread;
    if (shadowColor != null)     n.shadowColor = shadowColor;
    ref.read(canvasNodesProvider.notifier).state = [...nodes];
  }

  void _updateTypography(String id, {
    double? maxSize, double? minSize, String? fontFamily, String? fontWeight,
    int? fontColor, bool? hasShadow, bool? hasStroke,
    double? lineHeight, double? letterSpacing,
    double? shadowBlur, double? shadowOffset, int? shadowColor,
    double? strokeWidth, int? strokeColor,
  }) {
    final nodes = ref.read(canvasNodesProvider);
    final idx = nodes.indexWhere((n) => n.id == id);
    if (idx == -1 || nodes[idx].typography == null) return;
    final t = nodes[idx].typography!;
    nodes[idx].typography = TypographyConfig(
      fontFamily: fontFamily ?? t.fontFamily,
      fontWeight: fontWeight ?? t.fontWeight,
      maxSize: maxSize ?? t.maxSize,
      minSize: minSize ?? t.minSize,
      fontColor: fontColor ?? t.fontColor,
      lineHeight: lineHeight ?? t.lineHeight,
      letterSpacing: letterSpacing ?? t.letterSpacing,
      hasShadow: hasShadow ?? t.hasShadow,
      shadowColor: shadowColor ?? t.shadowColor,
      shadowBlur: shadowBlur ?? t.shadowBlur,
      shadowOffset: shadowOffset ?? t.shadowOffset,
      hasStroke: hasStroke ?? t.hasStroke,
      strokeColor: strokeColor ?? t.strokeColor,
      strokeWidth: strokeWidth ?? t.strokeWidth,
    );
    ref.read(canvasNodesProvider.notifier).state = [...nodes];
  }

  // ---------------------------------------------------------------------------
  // DIALOGS
  // ---------------------------------------------------------------------------

  void _showColorPickerModal({
    required int currentColor,
    required ValueChanged<int> onColorSelected,
    String title = 'Select Color',
  }) {
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => _ColorPickerDialog(
        title: title,
        initialColor: currentColor,
        onSelected: (c) {
          onColorSelected(c);
          Navigator.pop(ctx);
        },
      ),
    );
  }

  void _showSearchableFontPicker(String currentFont, ValueChanged<String> onSelected) {
    showDialog(
      context: context,
      builder: (ctx) => _FontPickerDialog(
        allFonts: _allFonts,
        currentFont: currentFont,
        onSelected: (f) { onSelected(f); Navigator.pop(ctx); },
      ),
    );
  }

  void _showLayerContextMenu(BuildContext context, DesignNode node, Offset globalPos) {
    showMenu(
      context: context,
      position: RelativeRect.fromLTRB(globalPos.dx, globalPos.dy, globalPos.dx + 200, globalPos.dy + 200),
      color: LumenColors.surfaceElevatedDark,
      items: <PopupMenuEntry<void>>[
        _ctxItem(Icons.content_copy_rounded, 'Duplicate', () => _duplicateNode(node.id)),
        _ctxItem(Icons.vertical_align_top_rounded, 'Bring to Front', () {
          final nodes = ref.read(canvasNodesProvider);
          final list = List<DesignNode>.from(nodes);
          list.remove(node);
          list.insert(0, node);
          ref.read(canvasNodesProvider.notifier).state = list;
        }),
        _ctxItem(Icons.vertical_align_bottom_rounded, 'Send to Back', () {
          final nodes = ref.read(canvasNodesProvider);
          final list = List<DesignNode>.from(nodes);
          list.remove(node);
          list.add(node);
          ref.read(canvasNodesProvider.notifier).state = list;
        }),
        const PopupMenuDivider(),
        _ctxItem(Icons.delete_rounded, 'Delete', () => _deleteNode(node.id), color: LumenColors.danger),
      ],
    );
  }

  PopupMenuItem<void> _ctxItem(IconData icon, String label, VoidCallback onTap, {Color? color}) {
    return PopupMenuItem<void>(
      onTap: onTap,
      child: Row(children: [
        Icon(icon, size: 15, color: color ?? Colors.white70),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(color: color ?? Colors.white, fontSize: 13)),
      ]),
    );
  }

  void _showSaveDialog() async {
    final currentTheme = ref.read(editingThemeProvider);
    List<PresentationTheme> themes = [];
    try { themes = await ref.read(themeRepositoryProvider).getAllThemes(); } catch (_) {}
    if (!mounted) return;

    String inputText = currentTheme.name;
    bool isOverwrite = themes.any((t) => t.name == inputText && !t.id.startsWith('default_'));
    PresentationTheme? themeToOverwrite = isOverwrite
        ? themes.firstWhere((t) => t.name == inputText)
        : null;
    final tc = TextEditingController(text: inputText);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        void check(String v) => setD(() {
          inputText = v.trim();
          themeToOverwrite = themes.where((t) => t.name == inputText && !t.id.startsWith('default_')).firstOrNull;
          isOverwrite = themeToOverwrite != null;
        });
        tc.addListener(() => check(tc.text));
        return AlertDialog(
          backgroundColor: LumenColors.surfaceElevatedDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          title: const Text('Save Theme', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
          content: SizedBox(width: 400, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownMenu<String>(
              controller: tc, width: 400, initialSelection: inputText,
              textStyle: const TextStyle(color: Colors.white),
              label: const Text('Theme Name', style: TextStyle(color: Colors.white54)),
              inputDecorationTheme: const InputDecorationTheme(
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: LumenColors.accentBlue)),
              ),
              dropdownMenuEntries: themes
                  .where((t) => !t.id.startsWith('default_'))
                  .map((t) => DropdownMenuEntry(value: t.name, label: t.name))
                  .toList(),
              onSelected: (v) { if (v != null) check(v); },
            ),
            if (isOverwrite) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: LumenColors.danger.withOpacity(0.1),
                  border: Border.all(color: LumenColors.danger),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(children: [
                  const Icon(Icons.warning_rounded, color: LumenColors.danger, size: 20),
                  const SizedBox(width: 12),
                  Expanded(child: Text(
                    'This will overwrite "$inputText". Are you sure?',
                    style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
                  )),
                ]),
              ),
            ],
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Colors.white54))),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: isOverwrite ? LumenColors.danger : LumenColors.accentBlue),
              onPressed: () async {
                if (inputText.isEmpty) return;
                final nodes = ref.read(canvasNodesProvider);
                final layers = nodes.asMap().entries.map<ThemeLayer>((e) {
                  final n = e.value;
                  return ThemeLayer(
                    id: n.id, name: n.name,
                    type: n.type == NodeType.media ? LayerType.media : LayerType.text,
                    bounds: LayoutBounds(
                      x: n.x / _canvasW, y: n.y / _canvasH,
                      width: n.width / _canvasW, height: n.height / _canvasH,
                    ),
                    zIndex: e.key, typography: n.typography, opacity: n.opacity,
                    cornerRadius: n.cornerRadius,
                    contentBinding: n.type == NodeType.media ? (n.mediaPath ?? '') : 'lyrics_current',
                  );
                }).toList();
                final finalTheme = PresentationTheme(
                  id: isOverwrite ? themeToOverwrite!.id : 'theme_${DateTime.now().millisecondsSinceEpoch}',
                  name: inputText,
                  category: currentTheme.category,
                  canvasBackgroundColor: currentTheme.canvasBackgroundColor,
                  layers: layers,
                );
                try { await ref.read(themeRepositoryProvider).saveTheme(finalTheme); } catch (_) {}
                if (ctx.mounted) { Navigator.pop(ctx); Navigator.pop(ctx, finalTheme); }
              },
              child: Text(isOverwrite ? 'Overwrite' : 'Save New Theme', style: const TextStyle(color: Colors.white)),
            ),
          ],
        );
      }),
    );
  }

  // =============================================================================
  // SECTION 4: ROOT BUILD
  // =============================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LumenColors.backgroundDark,
      body: Column(children: [
        _buildTopToolbar(),
        Expanded(child: Row(children: [
          _buildLeftLayerPanel(),
          Expanded(child: _buildInteractiveCanvas()),
          _buildRightPropertiesPanel(),
        ])),
      ]),
    );
  }

  // =============================================================================
  // SECTION 5: TOP TOOLBAR
  // =============================================================================

  Widget _buildTopToolbar() {
    final theme = ref.watch(editingThemeProvider);
    return Container(
      height: 52,
      decoration: const BoxDecoration(
        color: LumenColors.surfaceElevatedDark,
        border: Border(bottom: BorderSide(color: Colors.white10)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        // Back
        _ToolbarIconBtn(icon: Icons.close_rounded, tooltip: 'Close Studio', onTap: () => Navigator.of(context).pop()),
        const SizedBox(width: 12),
        Container(width: 1, height: 24, color: Colors.white10),
        const SizedBox(width: 12),
        const Icon(Icons.auto_awesome_rounded, color: LumenColors.accentBlue, size: 18),
        const SizedBox(width: 8),
        const Text('Theme Studio', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
        const SizedBox(width: 24),

        // Node creation tools
        _ToolbarIconBtn(icon: Icons.title_rounded, tooltip: 'Add Text Layer (T)', onTap: () => _spawnNode(NodeType.text)),
        _ToolbarIconBtn(icon: Icons.image_rounded, tooltip: 'Add Media Placeholder (M)', onTap: () => _spawnNode(NodeType.media)),
        _ToolbarIconBtn(icon: Icons.crop_square_rounded, tooltip: 'Add Shape (S)', onTap: () => _spawnNode(NodeType.shape)),

        const Spacer(),

        // Canvas background color
        Row(children: [
          const Text('BG', style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 1)),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _showColorPickerModal(
              currentColor: theme.canvasBackgroundColor,
              title: 'Canvas Background',
              onColorSelected: (c) {
                ref.read(editingThemeProvider.notifier).state = PresentationTheme(
                  id: theme.id, name: theme.name, category: theme.category,
                  layers: theme.layers, canvasBackgroundColor: c,
                );
              },
            ),
            child: Container(
              width: 28, height: 28,
              decoration: BoxDecoration(
                color: Color(theme.canvasBackgroundColor),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.white24),
              ),
              child: theme.canvasBackgroundColor == 0x00000000
                  ? CustomPaint(painter: _CheckerPainter())
                  : null,
            ),
          ),
        ]),
        const SizedBox(width: 20),
        Container(width: 1, height: 24, color: Colors.white10),
        const SizedBox(width: 20),

        // Save
        ElevatedButton.icon(
          icon: const Icon(Icons.save_rounded, size: 15),
          label: const Text('Save Theme'),
          style: ElevatedButton.styleFrom(
            backgroundColor: LumenColors.accentBlue,
            foregroundColor: Colors.white,
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
            minimumSize: const Size(0, 36),
          ),
          onPressed: _showSaveDialog,
        ),
      ]),
    );
  }

  // =============================================================================
  // SECTION 6: LEFT LAYER PANEL
  // =============================================================================

  Widget _buildLeftLayerPanel() {
    final nodes = ref.watch(canvasNodesProvider);
    final selectedIds = ref.watch(selectedNodeIdsProvider);

    return Container(
      width: 240,
      color: LumenColors.surfaceDark,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 8, 10),
          child: Row(children: [
            const Text('LAYERS', style: TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5)),
            const Spacer(),
            Tooltip(
              message: 'Add layer',
              child: InkWell(
                borderRadius: BorderRadius.circular(4),
                onTap: () => _spawnNode(NodeType.text),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.add_rounded, color: Colors.white38, size: 15),
                ),
              ),
            ),
          ]),
        ),
        const Divider(color: Colors.white10, height: 1),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 4),
            itemCount: nodes.length,
            onReorder: (oldIndex, newIndex) {
              if (newIndex > oldIndex) newIndex -= 1;
              final list = List<DesignNode>.from(nodes);
              final item = list.removeAt(oldIndex);
              list.insert(newIndex, item);
              ref.read(canvasNodesProvider.notifier).state = list;
            },
            itemBuilder: (ctx, index) {
              // layers panel top = front of stack
              final renderIndex = (nodes.length - 1) - index;
              final node = nodes[renderIndex];
              final isSelected = selectedIds.contains(node.id);

              final icon = node.type == NodeType.text
                  ? Icons.title_rounded
                  : node.type == NodeType.media
                  ? Icons.image_rounded
                  : Icons.crop_square_rounded;

              return GestureDetector(
                key: ValueKey(node.id),
                onSecondaryTapUp: (d) => _showLayerContextMenu(ctx, node, d.globalPosition),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: isSelected ? LumenColors.accentBlue.withOpacity(0.18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: ListTile(
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
                    leading: Icon(icon, color: isSelected ? LumenColors.accentBlue : Colors.white38, size: 15),
                    title: Text(
                      node.name,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.white60,
                        fontSize: 12.5,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      _LayerIconBtn(
                        icon: node.isLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                        onTap: () {
                          node.isLocked = !node.isLocked;
                          ref.read(canvasNodesProvider.notifier).state = [...nodes];
                        },
                      ),
                      _LayerIconBtn(
                        icon: node.isVisible ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                        onTap: () {
                          node.isVisible = !node.isVisible;
                          ref.read(canvasNodesProvider.notifier).state = [...nodes];
                        },
                      ),
                    ]),
                    onTap: () {
                      final shift = HardwareKeyboard.instance.isShiftPressed;
                      if (shift) {
                        final s = Set<String>.from(selectedIds);
                        s.contains(node.id) ? s.remove(node.id) : s.add(node.id);
                        ref.read(selectedNodeIdsProvider.notifier).state = s;
                      } else {
                        ref.read(selectedNodeIdsProvider.notifier).state = {node.id};
                      }
                    },
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  // =============================================================================
  // SECTION 7: CANVAS
  // =============================================================================

  Widget _buildInteractiveCanvas() {
    final nodes = ref.watch(canvasNodesProvider);
    final selectedIds = ref.watch(selectedNodeIdsProvider);
    final theme = ref.watch(editingThemeProvider);

    return DropTarget(
      onDragDone: (detail) {
        final files = detail.files;
        if (files.isEmpty) return;
        final file = files.first;
        final name = file.name.toLowerCase();
        final isImage = name.endsWith('.png') || name.endsWith('.jpg') ||
            name.endsWith('.jpeg') || name.endsWith('.webp');
        if (isImage) {
          final newNode = DesignNode(
            id: 'media_${DateTime.now().millisecondsSinceEpoch}',
            type: NodeType.media, name: file.name,
            x: (_canvasW - 640) / 2, y: (_canvasH - 360) / 2,
            width: 640, height: 360,
            mediaPath: file.path,
          );
          ref.read(canvasNodesProvider.notifier).state = [newNode, ...ref.read(canvasNodesProvider)];
          ref.read(selectedNodeIdsProvider.notifier).state = {newNode.id};
        }
      },
      child: Container(
        color: const Color(0xFF0E0E10),
        child: InteractiveViewer(
          transformationController: _transformationController,
          boundaryMargin: const EdgeInsets.all(3000),
          minScale: 0.05,
          maxScale: 8.0,
          constrained: false,
          onInteractionUpdate: (_) {
            ref.read(canvasScaleProvider.notifier).state =
                _transformationController.value.getMaxScaleOnAxis();
          },
          child: Center(
            child: Container(
              width: _canvasW, height: _canvasH,
              decoration: BoxDecoration(
                color: Color(theme.canvasBackgroundColor),
                boxShadow: const [BoxShadow(color: Colors.black, blurRadius: 60, spreadRadius: 20)],
                border: Border.all(color: Colors.white.withOpacity(0.12)),
              ),
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => ref.read(selectedNodeIdsProvider.notifier).state = {},
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // Checkerboard for transparent bg
                    if (theme.canvasBackgroundColor == 0x00000000)
                      Positioned.fill(child: CustomPaint(painter: _CheckerPainter(tileSize: 32))),

                    // Render nodes back-to-front (last in list = bottom)
                    ...nodes.reversed.where((n) => n.isVisible).map((node) {
                      return _buildCanvasNode(node, isSelected: selectedIds.contains(node.id));
                    }),

                    // Selection overlay
                    ..._buildSelectionOverlay(
                      nodes.where((n) => selectedIds.contains(n.id) && !n.isLocked && n.isVisible).toList(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCanvasNode(DesignNode node, {required bool isSelected}) {
    final scale = ref.watch(canvasScaleProvider);

    Widget content;
    if (node.type == NodeType.media) {
      content = node.mediaPath != null
          ? Image.file(File(node.mediaPath!), fit: BoxFit.cover, width: double.infinity, height: double.infinity)
          : _MediaPlaceholder();
    } else if (node.type == NodeType.shape) {
      content = _buildShapeContent(node);
    } else {
      content = _buildTextContent(node);
    }

    // Build decoration
    BoxDecoration decoration;
    if (node.type == NodeType.shape && node.fill.type != FillType.solid) {
      decoration = BoxDecoration(
        gradient: _buildGradient(node.fill),
        borderRadius: BorderRadius.circular(node.cornerRadius),
        border: node.strokeWidth > 0
            ? Border.all(color: Color(node.strokeColor), width: node.strokeWidth)
            : null,
        boxShadow: node.hasShadowEffect ? [
          BoxShadow(
            color: Color(node.shadowColor),
            blurRadius: node.shadowBlur,
            spreadRadius: node.shadowSpread,
            offset: Offset(node.shadowOffsetX, node.shadowOffsetY),
          )
        ] : null,
      );
    } else {
      decoration = BoxDecoration(
        color: node.type == NodeType.shape ? Color(node.fill.solidColor) : null,
        borderRadius: BorderRadius.circular(node.cornerRadius),
        border: node.strokeWidth > 0
            ? Border.all(color: Color(node.strokeColor), width: node.strokeWidth)
            : null,
        boxShadow: node.hasShadowEffect ? [
          BoxShadow(
            color: Color(node.shadowColor),
            blurRadius: node.shadowBlur,
            spreadRadius: node.shadowSpread,
            offset: Offset(node.shadowOffsetX, node.shadowOffsetY),
          )
        ] : null,
      );
    }

    return Positioned(
      left: node.x, top: node.y,
      width: node.width, height: node.height,
      child: Opacity(
        opacity: node.opacity,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) {
            final shift = HardwareKeyboard.instance.isShiftPressed;
            final cur = ref.read(selectedNodeIdsProvider);
            if (shift) {
              final s = Set<String>.from(cur);
              s.contains(node.id) ? s.remove(node.id) : s.add(node.id);
              ref.read(selectedNodeIdsProvider.notifier).state = s;
            } else {
              if (!cur.contains(node.id)) {
                ref.read(selectedNodeIdsProvider.notifier).state = {node.id};
              }
            }
          },
          onSecondaryTapUp: (d) => _showLayerContextMenu(context, node, d.globalPosition),
          onPanUpdate: (d) {
            if (node.isLocked) return;
            final s = ref.read(canvasScaleProvider);
            final ids = ref.read(selectedNodeIdsProvider);
            if (ids.contains(node.id)) {
              _translateGroup(d.delta.dx / s, d.delta.dy / s);
            } else {
              ref.read(selectedNodeIdsProvider.notifier).state = {node.id};
              _applyBounds(node.id, node.x + d.delta.dx / s, node.y + d.delta.dy / s, node.width, node.height);
            }
          },
          child: Container(
            decoration: decoration,
            child: ClipRRect(borderRadius: BorderRadius.circular(node.cornerRadius), child: content),
          ),
        ),
      ),
    );
  }

  Widget _buildShapeContent(DesignNode node) {
    if (node.fill.type == FillType.solid) {
      return Container(color: Color(node.fill.solidColor));
    }
    return Container(decoration: BoxDecoration(gradient: _buildGradient(node.fill)));
  }

  Widget _buildTextContent(DesignNode node) {
    final t = node.typography;
    if (t == null) return const SizedBox.shrink();
    TextStyle style;
    try {
      style = GoogleFonts.getFont(
        t.fontFamily,
        color: Color(t.fontColor),
        fontSize: t.maxSize,
        fontWeight: _parseFontWeight(t.fontWeight),
        height: t.lineHeight,
        letterSpacing: t.letterSpacing,
        shadows: t.hasShadow ? [
          Shadow(color: Color(t.shadowColor), blurRadius: t.shadowBlur, offset: Offset(t.shadowOffset, t.shadowOffset)),
        ] : null,
      );
    } catch (_) {
      style = TextStyle(
        color: Color(t.fontColor), fontSize: t.maxSize,
        fontWeight: _parseFontWeight(t.fontWeight),
        height: t.lineHeight, letterSpacing: t.letterSpacing,
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(widget.previewText, textAlign: TextAlign.center, style: style),
      ),
    );
  }

  Gradient _buildGradient(NodeFill fill) {
    final stops = fill.gradientStops.isEmpty
        ? [GradientStop(position: 0, color: 0xFF000000), GradientStop(position: 1, color: 0x00000000)]
        : fill.gradientStops;
    final colors = stops.map((s) => Color(s.color)).toList();
    final positions = stops.map((s) => s.position).toList();
    final angle = fill.gradientAngle * (math.pi / 180.0);
    if (fill.type == FillType.radialGradient) {
      return RadialGradient(colors: colors, stops: positions);
    }
    return LinearGradient(
      colors: colors, stops: positions,
      begin: Alignment(-math.sin(angle), -math.cos(angle)),
      end: Alignment(math.sin(angle), math.cos(angle)),
    );
  }

  FontWeight _parseFontWeight(String w) {
    switch (w) {
      case 'w100': return FontWeight.w100;
      case 'w200': return FontWeight.w200;
      case 'w300': return FontWeight.w300;
      case 'w400': return FontWeight.w400;
      case 'w500': return FontWeight.w500;
      case 'w600': return FontWeight.w600;
      case 'w700': return FontWeight.w700;
      case 'w800': return FontWeight.w800;
      case 'w900': return FontWeight.w900;
      default: return FontWeight.w700;
    }
  }

  // ---------------------------------------------------------------------------
  // SELECTION OVERLAY (Figma handles)
  // ---------------------------------------------------------------------------

  List<Widget> _buildSelectionOverlay(List<DesignNode> selected) {
    if (selected.isEmpty) return [];
    final scale = ref.watch(canvasScaleProvider);
    final vs = 9.0 / scale;
    final hs = 36.0 / scale;

    // Compute unified bounding box
    double minX = selected.first.x, minY = selected.first.y;
    double maxX = selected.first.x + selected.first.width;
    double maxY = selected.first.y + selected.first.height;
    for (var i = 1; i < selected.length; i++) {
      final n = selected[i];
      minX = math.min(minX, n.x); minY = math.min(minY, n.y);
      maxX = math.max(maxX, n.x + n.width); maxY = math.max(maxY, n.y + n.height);
    }
    final gW = maxX - minX;
    final gH = maxY - minY;

    Widget handle(double cx, double cy, MouseCursor cursor, Function(double, double) onDrag) {
      return Positioned(
        left: cx - hs / 2, top: cy - hs / 2, width: hs, height: hs,
        child: MouseRegion(
          cursor: cursor,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) => onDrag(d.delta.dx / scale, d.delta.dy / scale),
            child: Center(
              child: Container(
                width: vs, height: vs,
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: LumenColors.accentBlue, width: math.max(1.0, vs * 0.2)),
                  boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 3)],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Per-node resize or group resize
    void resizeAll(String corner, double dx, double dy) {
      for (final n in selected) {
        switch (corner) {
          case 'tl':
            _applyBounds(n.id, n.x + dx, n.y + dy, n.width - dx, n.height - dy);
          case 'tr':
            _applyBounds(n.id, n.x, n.y + dy, n.width + dx, n.height - dy);
          case 'bl':
            _applyBounds(n.id, n.x + dx, n.y, n.width - dx, n.height + dy);
          case 'br':
            _applyBounds(n.id, n.x, n.y, n.width + dx, n.height + dy);
          case 'tc':
            _applyBounds(n.id, n.x, n.y + dy, n.width, n.height - dy);
          case 'bc':
            _applyBounds(n.id, n.x, n.y, n.width, n.height + dy);
          case 'ml':
            _applyBounds(n.id, n.x + dx, n.y, n.width - dx, n.height);
          case 'mr':
            _applyBounds(n.id, n.x, n.y, n.width + dx, n.height);
        }
      }
    }

    return [
      // Selection border
      Positioned(
        left: minX, top: minY, width: gW, height: gH,
        child: IgnorePointer(child: Container(
          decoration: BoxDecoration(border: Border.all(color: LumenColors.accentBlue, width: 1.5 / scale)),
        )),
      ),
      // Dimension label
      Positioned(
        left: minX, top: minY - 22 / scale,
        child: IgnorePointer(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(color: LumenColors.accentBlue, borderRadius: BorderRadius.circular(3)),
          child: Text(
            '${gW.toStringAsFixed(0)} × ${gH.toStringAsFixed(0)}',
            style: TextStyle(color: Colors.white, fontSize: 10 / scale, fontWeight: FontWeight.w600),
          ),
        )),
      ),
      // Handles
      handle(minX, minY, SystemMouseCursors.resizeUpLeftDownRight, (dx, dy) => resizeAll('tl', dx, dy)),
      handle(minX + gW, minY, SystemMouseCursors.resizeUpRightDownLeft, (dx, dy) => resizeAll('tr', dx, dy)),
      handle(minX, minY + gH, SystemMouseCursors.resizeUpRightDownLeft, (dx, dy) => resizeAll('bl', dx, dy)),
      handle(minX + gW, minY + gH, SystemMouseCursors.resizeUpLeftDownRight, (dx, dy) => resizeAll('br', dx, dy)),
      handle(minX + gW / 2, minY, SystemMouseCursors.resizeUpDown, (dx, dy) => resizeAll('tc', dx, dy)),
      handle(minX + gW / 2, minY + gH, SystemMouseCursors.resizeUpDown, (dx, dy) => resizeAll('bc', dx, dy)),
      handle(minX, minY + gH / 2, SystemMouseCursors.resizeLeftRight, (dx, dy) => resizeAll('ml', dx, dy)),
      handle(minX + gW, minY + gH / 2, SystemMouseCursors.resizeLeftRight, (dx, dy) => resizeAll('mr', dx, dy)),
    ];
  }

  // =============================================================================
  // SECTION 8: RIGHT PROPERTIES PANEL
  // =============================================================================

  Widget _buildRightPropertiesPanel() {
    final nodes = ref.watch(canvasNodesProvider);
    final selectedIds = ref.watch(selectedNodeIdsProvider);

    // Empty state
    if (selectedIds.isEmpty) {
      return Container(
        width: 260,
        color: LumenColors.surfaceDark,
        child: const Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.touch_app_rounded, color: Colors.white12, size: 36),
            SizedBox(height: 10),
            Text('Select a layer\nto inspect', textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white24, fontSize: 12, height: 1.5)),
          ]),
        ),
      );
    }

    // Multi-selection hint
    if (selectedIds.length > 1) {
      final sel = nodes.where((n) => selectedIds.contains(n.id)).toList();
      return Container(
        width: 260,
        color: LumenColors.surfaceDark,
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${selectedIds.length} LAYERS', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('${sel.map((n) => n.name).join(', ')}',
              style: const TextStyle(color: Colors.white38, fontSize: 11), overflow: TextOverflow.ellipsis, maxLines: 2),
          const Divider(color: Colors.white10, height: 28),
          const Text('ALIGNMENT', style: _sectionLabelStyle),
          const SizedBox(height: 10),
          _buildAlignmentGrid(sel.first.id),
          const Divider(color: Colors.white10, height: 28),
          const Text('Move and resize selected layers\ntogether on the canvas.',
              style: TextStyle(color: Colors.white38, fontSize: 12, height: 1.5)),
        ]),
      );
    }

    final node = nodes.where((n) => n.id == selectedIds.first).firstOrNull;
    if (node == null) return const SizedBox(width: 260);

    return Container(
      width: 260,
      color: LumenColors.surfaceDark,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          // Node name
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
            child: Row(children: [
              Icon(
                node.type == NodeType.text ? Icons.title_rounded : node.type == NodeType.media ? Icons.image_rounded : Icons.crop_square_rounded,
                size: 13, color: LumenColors.accentBlue,
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(node.name, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis)),
            ]),
          ),

          // ── POSITION ──
          _InspectorSection(title: 'POSITION', sectionKey: 'position', children: [
            _buildAlignmentGrid(node.id),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _NumInput(label: 'X', value: node.x,
                  onChange: (v) => _applyBounds(node.id, v, node.y, node.width, node.height))),
              const SizedBox(width: 8),
              Expanded(child: _NumInput(label: 'Y', value: node.y,
                  onChange: (v) => _applyBounds(node.id, node.x, v, node.width, node.height))),
              const SizedBox(width: 8),
              Expanded(child: _NumInput(label: 'R°', value: node.rotation,
                  onChange: (v) => _updateAppearance(node.id, rotation: v))),
            ]),
          ]),

          // ── DIMENSIONS ──
          _InspectorSection(title: 'DIMENSIONS', sectionKey: 'dimensions', children: [
            Row(children: [
              Expanded(child: _NumInput(label: 'W', value: node.width,
                  onChange: (v) => _applyBounds(node.id, node.x, node.y, v, node.height))),
              const SizedBox(width: 8),
              Expanded(child: _NumInput(label: 'H', value: node.height,
                  onChange: (v) => _applyBounds(node.id, node.x, node.y, node.width, v))),
            ]),
          ]),

          // ── APPEARANCE ──
          _InspectorSection(title: 'APPEARANCE', sectionKey: 'appearance', children: [
            Row(children: [
              Expanded(child: _NumInput(label: 'Opacity', value: node.opacity * 100, suffix: '%',
                  onChange: (v) => _updateAppearance(node.id, opacity: v / 100))),
              const SizedBox(width: 8),
              Expanded(child: _NumInput(label: 'Radius', value: node.cornerRadius,
                  onChange: (v) => _updateAppearance(node.id, cornerRadius: v))),
            ]),
          ]),

          // ── TYPOGRAPHY ── (text nodes only)
          if (node.type == NodeType.text && node.typography != null)
            _InspectorSection(title: 'TYPOGRAPHY', sectionKey: 'typography', children: [
              _buildTypographyInspector(node),
            ]),

          // ── FILL ──
          _InspectorSection(title: 'FILL', sectionKey: 'fill', children: [
            _buildFillInspector(node),
          ]),

          // ── STROKE ──
          _InspectorSection(title: 'STROKE', sectionKey: 'stroke', children: [
            _buildStrokeInspector(node),
          ]),

          // ── SHADOW ──
          _InspectorSection(title: 'DROP SHADOW', sectionKey: 'shadow', children: [
            _buildShadowInspector(node),
          ]),

          const SizedBox(height: 24),

          // Delete action
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.delete_outline_rounded, size: 14, color: LumenColors.danger),
              label: const Text('Delete Layer', style: TextStyle(color: LumenColors.danger, fontSize: 12)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: LumenColors.danger, width: 0.5),
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onPressed: () => _deleteNode(node.id),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // INSPECTOR SUB-PANELS
  // ---------------------------------------------------------------------------

  Widget _buildAlignmentGrid(String nodeId) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      _AlignBtn(icon: Icons.align_horizontal_left_rounded, tip: 'Align Left', onTap: () => _alignNode(nodeId, 'left')),
      _AlignBtn(icon: Icons.align_horizontal_center_rounded, tip: 'Center H', onTap: () => _alignNode(nodeId, 'center_h')),
      _AlignBtn(icon: Icons.align_horizontal_right_rounded, tip: 'Align Right', onTap: () => _alignNode(nodeId, 'right')),
      _AlignBtn(icon: Icons.align_vertical_top_rounded, tip: 'Align Top', onTap: () => _alignNode(nodeId, 'top')),
      _AlignBtn(icon: Icons.align_vertical_center_rounded, tip: 'Center V', onTap: () => _alignNode(nodeId, 'center_v')),
      _AlignBtn(icon: Icons.align_vertical_bottom_rounded, tip: 'Align Bottom', onTap: () => _alignNode(nodeId, 'bottom')),
    ]);
  }

  Widget _buildTypographyInspector(DesignNode node) {
    final t = node.typography!;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Font family selector
      GestureDetector(
        onTap: () => _showSearchableFontPicker(t.fontFamily, (f) => _updateTypography(node.id, fontFamily: f)),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.black38, borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.white10),
          ),
          child: Row(children: [
            Expanded(child: Text(t.fontFamily, style: TextStyle(
              color: Colors.white, fontSize: 13,
              fontFamily: (() { try { return GoogleFonts.getFont(t.fontFamily).fontFamily; } catch (_) { return null; } })(),
            ))),
            const Icon(Icons.unfold_more_rounded, color: Colors.white38, size: 14),
          ]),
        ),
      ),
      const SizedBox(height: 8),

      // Font weight
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white10)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true, dropdownColor: LumenColors.surfaceElevatedDark,
            value: t.fontWeight,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            items: const [
              DropdownMenuItem(value: 'w300', child: Text('Light 300')),
              DropdownMenuItem(value: 'w400', child: Text('Regular 400')),
              DropdownMenuItem(value: 'w500', child: Text('Medium 500')),
              DropdownMenuItem(value: 'w600', child: Text('SemiBold 600')),
              DropdownMenuItem(value: 'w700', child: Text('Bold 700')),
              DropdownMenuItem(value: 'w800', child: Text('ExtraBold 800')),
              DropdownMenuItem(value: 'w900', child: Text('Black 900')),
            ],
            onChanged: (v) { if (v != null) _updateTypography(node.id, fontWeight: v); },
          ),
        ),
      ),
      const SizedBox(height: 10),

      // Font color
      Row(children: [
        const Text('Color', style: TextStyle(color: Colors.white54, fontSize: 12)),
        const Spacer(),
        _ColorSwatch(
          color: Color(t.fontColor),
          onTap: () => _showColorPickerModal(
            currentColor: t.fontColor, title: 'Font Color',
            onColorSelected: (c) => _updateTypography(node.id, fontColor: c),
          ),
        ),
        const SizedBox(width: 8),
        Text('#${t.fontColor.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
            style: const TextStyle(color: Colors.white54, fontFamily: 'monospace', fontSize: 11)),
      ]),
      const SizedBox(height: 12),

      // Size inputs
      Row(children: [
        Expanded(child: _NumInput(label: 'Max', value: t.maxSize, suffix: 'px',
            onChange: (v) => _updateTypography(node.id, maxSize: v.clamp(8, 400)))),
        const SizedBox(width: 8),
        Expanded(child: _NumInput(label: 'Min', value: t.minSize, suffix: 'px',
            onChange: (v) => _updateTypography(node.id, minSize: v.clamp(6, 200)))),
      ]),
      const SizedBox(height: 10),

      // Line height & letter spacing
      Row(children: [
        Expanded(child: _NumInput(label: 'LH', value: t.lineHeight, suffix: 'x',
            onChange: (v) => _updateTypography(node.id, lineHeight: v.clamp(0.5, 4.0)))),
        const SizedBox(width: 8),
        Expanded(child: _NumInput(label: 'LS', value: t.letterSpacing, suffix: 'px',
            onChange: (v) => _updateTypography(node.id, letterSpacing: v.clamp(-20, 100)))),
      ]),
      const SizedBox(height: 12),

      // Shadow toggle + params
      _ToggleRow(label: 'Drop Shadow', value: t.hasShadow,
          onChange: (v) => _updateTypography(node.id, hasShadow: v)),
      if (t.hasShadow) ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _NumInput(label: 'Blur', value: t.shadowBlur,
              onChange: (v) => _updateTypography(node.id, shadowBlur: v.clamp(0, 100)))),
          const SizedBox(width: 8),
          Expanded(child: _NumInput(label: 'Offset', value: t.shadowOffset,
              onChange: (v) => _updateTypography(node.id, shadowOffset: v))),
          const SizedBox(width: 8),
          _ColorSwatch(
            color: Color(t.shadowColor),
            onTap: () => _showColorPickerModal(
              currentColor: t.shadowColor, title: 'Shadow Color',
              onColorSelected: (c) => _updateTypography(node.id, shadowColor: c),
            ),
          ),
        ]),
      ],
      const SizedBox(height: 6),

      // Stroke toggle + params
      _ToggleRow(label: 'Contrast Stroke', value: t.hasStroke,
          onChange: (v) => _updateTypography(node.id, hasStroke: v)),
      if (t.hasStroke) ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _NumInput(label: 'Width', value: t.strokeWidth,
              onChange: (v) => _updateTypography(node.id, strokeWidth: v.clamp(0, 50)))),
          const SizedBox(width: 8),
          _ColorSwatch(
            color: Color(t.strokeColor),
            onTap: () => _showColorPickerModal(
              currentColor: t.strokeColor, title: 'Stroke Color',
              onColorSelected: (c) => _updateTypography(node.id, strokeColor: c),
            ),
          ),
          const SizedBox(width: 8),
          Text('#${t.strokeColor.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
              style: const TextStyle(color: Colors.white38, fontFamily: 'monospace', fontSize: 11)),
        ]),
      ],
    ]);
  }

  Widget _buildFillInspector(DesignNode node) {
    final fill = node.fill;

    // Fill type segmented control
    Widget typeControl = Row(children: [
      _SegBtn(label: 'Solid', active: fill.type == FillType.solid,
          onTap: () => _updateAppearance(node.id, fill: fill.copyWith(type: FillType.solid))),
      const SizedBox(width: 4),
      _SegBtn(label: 'Linear', active: fill.type == FillType.linearGradient,
          onTap: () {
            var f = fill.copyWith(type: FillType.linearGradient);
            if (f.gradientStops.isEmpty) {
              f = f.copyWith(gradientStops: [
                GradientStop(position: 0, color: 0xFF1E40AF),
                GradientStop(position: 1, color: 0x00000000),
              ]);
            }
            _updateAppearance(node.id, fill: f);
          }),
      const SizedBox(width: 4),
      _SegBtn(label: 'Radial', active: fill.type == FillType.radialGradient,
          onTap: () {
            var f = fill.copyWith(type: FillType.radialGradient);
            if (f.gradientStops.isEmpty) {
              f = f.copyWith(gradientStops: [
                GradientStop(position: 0, color: 0xFF3B82F6),
                GradientStop(position: 1, color: 0x00000000),
              ]);
            }
            _updateAppearance(node.id, fill: f);
          }),
    ]);

    Widget content;
    if (fill.type == FillType.solid) {
      content = Row(children: [
        _ColorSwatch(
          color: Color(fill.solidColor), size: 28,
          onTap: () => _showColorPickerModal(
            currentColor: fill.solidColor, title: 'Fill Color',
            onColorSelected: (c) => _updateAppearance(node.id, fill: fill.copyWith(solidColor: c)),
          ),
        ),
        const SizedBox(width: 10),
        Text('#${fill.solidColor.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
            style: const TextStyle(color: Colors.white70, fontFamily: 'monospace', fontSize: 12)),
        const Spacer(),
        SizedBox(
          width: 76,
          child: _NumInput(label: 'A', value: ((fill.solidColor >> 24) & 0xFF) / 255 * 100, suffix: '%',
              onChange: (v) {
                final a = ((v.clamp(0, 100) / 100) * 255).toInt();
                final rgb = fill.solidColor & 0x00FFFFFF;
                _updateAppearance(node.id, fill: fill.copyWith(solidColor: (a << 24) | rgb));
              }),
        ),
      ]);
    } else {
      // Gradient stops
      final stops = fill.gradientStops;
      content = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Gradient angle for linear
        if (fill.type == FillType.linearGradient)
          _NumInput(label: 'Angle', value: fill.gradientAngle, suffix: '°',
              onChange: (v) => _updateAppearance(node.id, fill: fill.copyWith(gradientAngle: v))),

        // Preview bar
        const SizedBox(height: 10),
        Container(
          height: 20,
          decoration: BoxDecoration(
            gradient: _buildGradient(fill),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.white12),
          ),
        ),
        const SizedBox(height: 10),

        // Stops
        ...stops.asMap().entries.map((e) {
          final i = e.key;
          final stop = e.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: [
              _ColorSwatch(
                color: Color(stop.color), size: 22,
                onTap: () => _showColorPickerModal(
                  currentColor: stop.color, title: 'Stop Color',
                  onColorSelected: (c) {
                    final newStops = List<GradientStop>.from(stops);
                    newStops[i] = stop.copyWith(color: c);
                    _updateAppearance(node.id, fill: fill.copyWith(gradientStops: newStops));
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _NumInput(label: 'Pos', value: stop.position * 100, suffix: '%',
                  onChange: (v) {
                    final newStops = List<GradientStop>.from(stops);
                    newStops[i] = stop.copyWith(position: (v / 100).clamp(0.0, 1.0));
                    _updateAppearance(node.id, fill: fill.copyWith(gradientStops: newStops));
                  })),
              const SizedBox(width: 4),
              if (stops.length > 2)
                InkWell(
                  onTap: () {
                    final newStops = List<GradientStop>.from(stops)..removeAt(i);
                    _updateAppearance(node.id, fill: fill.copyWith(gradientStops: newStops));
                  },
                  child: const Icon(Icons.close_rounded, size: 13, color: Colors.white38),
                ),
            ]),
          );
        }),
        TextButton.icon(
          icon: const Icon(Icons.add_rounded, size: 13),
          label: const Text('Add stop', style: TextStyle(fontSize: 12)),
          style: TextButton.styleFrom(foregroundColor: LumenColors.accentBlue, padding: EdgeInsets.zero, minimumSize: const Size(0, 24)),
          onPressed: () {
            final newStops = List<GradientStop>.from(stops)
              ..add(GradientStop(position: 0.5, color: 0xFFFFFFFF));
            _updateAppearance(node.id, fill: fill.copyWith(gradientStops: newStops));
          },
        ),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      typeControl,
      const SizedBox(height: 12),
      content,
    ]);
  }

  Widget _buildStrokeInspector(DesignNode node) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        _ColorSwatch(
          color: Color(node.strokeColor), size: 24,
          onTap: () => _showColorPickerModal(
            currentColor: node.strokeColor, title: 'Stroke Color',
            onColorSelected: (c) => _updateAppearance(node.id, strokeColor: c),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: _NumInput(label: 'Width', value: node.strokeWidth,
            onChange: (v) => _updateAppearance(node.id, strokeWidth: v))),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white10)),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: node.strokePosition,
                dropdownColor: LumenColors.surfaceElevatedDark,
                style: const TextStyle(color: Colors.white, fontSize: 12),
                isExpanded: true,
                items: ['Inside', 'Center', 'Outside']
                    .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                    .toList(),
                onChanged: (v) { if (v != null) _updateAppearance(node.id, strokePosition: v); },
              ),
            ),
          ),
        ),
      ]),
    ]);
  }

  Widget _buildShadowInspector(DesignNode node) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _ToggleRow(label: 'Enable', value: node.hasShadowEffect,
          onChange: (v) => _updateAppearance(node.id, hasShadowEffect: v)),
      if (node.hasShadowEffect) ...[
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _NumInput(label: 'X', value: node.shadowOffsetX,
              onChange: (v) => _updateAppearance(node.id, shadowOffsetX: v))),
          const SizedBox(width: 8),
          Expanded(child: _NumInput(label: 'Y', value: node.shadowOffsetY,
              onChange: (v) => _updateAppearance(node.id, shadowOffsetY: v))),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _NumInput(label: 'Blur', value: node.shadowBlur,
              onChange: (v) => _updateAppearance(node.id, shadowBlur: v))),
          const SizedBox(width: 8),
          Expanded(child: _NumInput(label: 'Spread', value: node.shadowSpread,
              onChange: (v) => _updateAppearance(node.id, shadowSpread: v))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          const Text('Color', style: TextStyle(color: Colors.white54, fontSize: 12)),
          const Spacer(),
          _ColorSwatch(
            color: Color(node.shadowColor), size: 24,
            onTap: () => _showColorPickerModal(
              currentColor: node.shadowColor, title: 'Shadow Color',
              onColorSelected: (c) => _updateAppearance(node.id, shadowColor: c),
            ),
          ),
          const SizedBox(width: 8),
          Text('#${node.shadowColor.toRadixString(16).padLeft(8, '0').toUpperCase()}',
              style: const TextStyle(color: Colors.white38, fontFamily: 'monospace', fontSize: 11)),
        ]),
      ],
    ]);
  }
}

// =============================================================================
// SECTION 9: HELPER WIDGETS
// =============================================================================

const _sectionLabelStyle = TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.5);

class _InspectorSection extends ConsumerWidget {
  final String title;
  final String sectionKey;
  final List<Widget> children;
  const _InspectorSection({required this.title, required this.sectionKey, required this.children});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expanded = ref.watch(_inspectorSectionsProvider).contains(sectionKey);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      InkWell(
        onTap: () {
          final s = Set<String>.from(ref.read(_inspectorSectionsProvider));
          expanded ? s.remove(sectionKey) : s.add(sectionKey);
          ref.read(_inspectorSectionsProvider.notifier).state = s;
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(children: [
            Text(title, style: _sectionLabelStyle),
            const Spacer(),
            Icon(expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                color: Colors.white24, size: 14),
          ]),
        ),
      ),
      if (expanded)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      const Divider(color: Colors.white10, height: 1),
    ]);
  }
}

/// Scrub-to-edit + text field number input (Figma style)
class _NumInput extends StatefulWidget {
  final String label;
  final double value;
  final String suffix;
  final Function(double) onChange;
  const _NumInput({required this.label, required this.value, required this.onChange, this.suffix = ''});

  @override
  State<_NumInput> createState() => _NumInputState();
}

class _NumInputState extends State<_NumInput> {
  late TextEditingController _ctrl;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: _fmt(widget.value));
  }

  @override
  void didUpdateWidget(_NumInput old) {
    super.didUpdateWidget(old);
    if (!_editing && old.value != widget.value) {
      _ctrl.text = _fmt(widget.value);
    }
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  String _fmt(double v) => v == v.truncate().toDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  void _submit(String text) {
    final parsed = double.tryParse(text);
    if (parsed != null) widget.onChange(parsed);
    setState(() { _editing = false; _ctrl.text = _fmt(widget.value); });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1C),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: _editing ? LumenColors.accentBlue : Colors.white10),
      ),
      child: Row(children: [
        // Scrub label
        MouseRegion(
          cursor: SystemMouseCursors.resizeLeftRight,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanUpdate: (d) => widget.onChange(widget.value + d.delta.dx),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
              child: Text(widget.label,
                  style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            ),
          ),
        ),
        Container(width: 1, height: 16, color: Colors.white10),
        // Editable value
        Expanded(
          child: TextField(
            controller: _ctrl,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: 'monospace'),
            decoration: const InputDecoration(border: InputBorder.none, isDense: true, contentPadding: EdgeInsets.zero),
            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*\.?\d*'))],
            onTap: () => setState(() => _editing = true),
            onSubmitted: _submit,
            onEditingComplete: () => _submit(_ctrl.text),
          ),
        ),
        if (widget.suffix.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(right: 5),
            child: Text(widget.suffix, style: const TextStyle(color: Colors.white24, fontSize: 10)),
          ),
      ]),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;
  final double size;
  const _ColorSwatch({required this.color, required this.onTap, this.size = 26});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size, height: size,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.white30, width: 1.5),
          boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 3)],
        ),
        child: color.alpha == 0
            ? CustomPaint(painter: _CheckerPainter(tileSize: size / 3))
            : null,
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChange;
  const _ToggleRow({required this.label, required this.value, required this.onChange});

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      const Spacer(),
      Transform.scale(
        scale: 0.8,
        child: Switch(value: value, activeColor: LumenColors.accentBlue, onChanged: onChange),
      ),
    ]);
  }
}

class _AlignBtn extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback onTap;
  const _AlignBtn({required this.icon, required this.tip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tip,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.04),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.white10),
          ),
          child: Icon(icon, color: Colors.white54, size: 14),
        ),
      ),
    );
  }
}

class _SegBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _SegBtn({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? LumenColors.accentBlue : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: active ? LumenColors.accentBlue : Colors.white10),
        ),
        child: Text(label, style: TextStyle(
          color: active ? Colors.white : Colors.white54,
          fontSize: 11, fontWeight: active ? FontWeight.w600 : FontWeight.normal,
        )),
      ),
    );
  }
}

class _ToolbarIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _ToolbarIconBtn({required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(5),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          child: Icon(icon, color: Colors.white60, size: 18),
        ),
      ),
    );
  }
}

class _LayerIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _LayerIconBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(3),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Icon(icon, color: Colors.white24, size: 13),
      ),
    );
  }
}

class _MediaPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1A1A2E),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.image_outlined, color: Color(0xFF3B82F6), size: 40),
        const SizedBox(height: 8),
        const Text('Media Placeholder', style: TextStyle(color: Colors.white38, fontSize: 12)),
        const SizedBox(height: 4),
        Text('Drop image or video here', style: TextStyle(color: Colors.white24, fontSize: 10)),
      ]),
    );
  }
}

// =============================================================================
// SECTION 10: DIALOGS
// =============================================================================

class _ColorPickerDialog extends StatefulWidget {
  final String title;
  final int initialColor;
  final ValueChanged<int> onSelected;
  const _ColorPickerDialog({required this.title, required this.initialColor, required this.onSelected});

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late int _currentColor;
  late TextEditingController _hexCtrl;
  late double _hue, _sat, _val, _alpha;

  static const _presets = [
    0xFFFFFFFF, 0xFF000000, 0xFFEF4444, 0xFFF97316, 0xFFF59E0B, 0xFF22C55E,
    0xFF10B981, 0xFF06B6D4, 0xFF3B82F6, 0xFF8B5CF6, 0xFFEC4899, 0xFF6B7280,
    0xAA000000, 0x80000000, 0x55000000, 0x00000000,
  ];

  @override
  void initState() {
    super.initState();
    _currentColor = widget.initialColor;
    _hexCtrl = TextEditingController(text: _toHex(_currentColor));
    _fromInt(_currentColor);
  }

  void _fromInt(int c) {
    _alpha = ((c >> 24) & 0xFF) / 255.0;
    final r = ((c >> 16) & 0xFF) / 255.0;
    final g = ((c >> 8) & 0xFF) / 255.0;
    final b = (c & 0xFF) / 255.0;
    final hsv = HSVColor.fromColor(Color.fromRGBO((r * 255).toInt(), (g * 255).toInt(), (b * 255).toInt(), 1.0));
    _hue = hsv.hue; _sat = hsv.saturation; _val = hsv.value;
  }

  int _toInt() {
    final c = HSVColor.fromAHSV(_alpha, _hue, _sat, _val).toColor();
    return ((_alpha * 255).toInt() << 24) | ((c.red) << 16) | ((c.green) << 8) | c.blue;
  }

  String _toHex(int c) => c.toRadixString(16).padLeft(8, '0').toUpperCase();

  void _onHexInput(String hex) {
    final clean = hex.replaceAll('#', '');
    if (clean.length == 6 || clean.length == 8) {
      final v = int.tryParse(clean.length == 6 ? 'FF$clean' : clean, radix: 16);
      if (v != null) setState(() { _currentColor = v; _fromInt(v); });
    }
  }

  @override
  void dispose() { _hexCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.all(20),
      title: Text(widget.title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
      content: SizedBox(width: 280, child: Column(mainAxisSize: MainAxisSize.min, children: [

        // SV picker
        GestureDetector(
          onPanUpdate: (d) {
            final box = context.findRenderObject() as RenderBox?;
            if (box == null) return;
            // Simple normalized scrub: map horizontal to sat, vertical to val
            setState(() {
              _sat = (_sat + d.delta.dx / 200).clamp(0.0, 1.0);
              _val = (_val - d.delta.dy / 200).clamp(0.0, 1.0);
              _currentColor = _toInt();
              _hexCtrl.text = _toHex(_currentColor);
            });
          },
          child: Container(
            height: 160, width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              gradient: LinearGradient(colors: [Colors.white, HSVColor.fromAHSV(1, _hue, 1, 1).toColor()]),
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black]),
              ),
              child: Stack(children: [
                Positioned(
                  left: _sat * (260) - 6,
                  top: (1 - _val) * 160 - 6,
                  child: Container(
                    width: 12, height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(_toInt()),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Hue slider
        _buildGradientSlider(
          value: _hue / 360,
          gradient: LinearGradient(colors: List.generate(7, (i) => HSVColor.fromAHSV(1, i * 60.0, 1, 1).toColor())),
          onChanged: (v) => setState(() { _hue = v * 360; _currentColor = _toInt(); _hexCtrl.text = _toHex(_currentColor); }),
        ),
        const SizedBox(height: 6),

        // Alpha slider
        _buildGradientSlider(
          value: _alpha,
          gradient: LinearGradient(colors: [Colors.transparent, Color((_toInt()) | 0xFF000000).withOpacity(1)]),
          onChanged: (v) => setState(() { _alpha = v; _currentColor = _toInt(); _hexCtrl.text = _toHex(_currentColor); }),
        ),
        const SizedBox(height: 12),

        // Hex + preview
        Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: Color(_toInt()),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: Colors.white24),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _hexCtrl,
              style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 13),
              decoration: InputDecoration(
                prefixText: '#',
                prefixStyle: const TextStyle(color: Colors.white38),
                filled: true, fillColor: Colors.black38,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(5), borderSide: BorderSide.none),
                isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              ),
              onChanged: _onHexInput,
            ),
          ),
        ]),
        const SizedBox(height: 14),

        // Preset swatches
        Wrap(spacing: 6, runSpacing: 6, children: _presets.map((c) {
          final isSelected = c == _currentColor;
          return GestureDetector(
            onTap: () => setState(() {
              _currentColor = c; _fromInt(c);
              _hexCtrl.text = _toHex(c);
            }),
            child: Container(
              width: 26, height: 26,
              decoration: BoxDecoration(
                color: Color(c),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: isSelected ? LumenColors.accentBlue : Colors.white24, width: isSelected ? 2 : 1),
                boxShadow: isSelected ? [const BoxShadow(color: LumenColors.accentBlue, blurRadius: 4)] : null,
              ),
              child: c == 0x00000000 ? CustomPaint(painter: _CheckerPainter()) : null,
            ),
          );
        }).toList()),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel', style: TextStyle(color: Colors.white38))),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: LumenColors.accentBlue, foregroundColor: Colors.white),
          onPressed: () => widget.onSelected(_toInt()),
          child: const Text('Apply'),
        ),
      ],
    );
  }

  Widget _buildGradientSlider({required double value, required Gradient gradient, required ValueChanged<double> onChanged}) {
    return GestureDetector(
      onPanUpdate: (d) {
        final box = context.findRenderObject() as RenderBox?;
        if (box == null) return;
        onChanged((value + d.delta.dx / 260).clamp(0.0, 1.0));
      },
      child: Container(
        height: 14,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: Colors.white10),
        ),
        child: Stack(children: [
          Positioned(
            left: (value * 240).clamp(0, 240),
            top: 1,
            child: Container(
              width: 12, height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle, color: Colors.white,
                border: Border.all(color: Colors.black26),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _FontPickerDialog extends StatefulWidget {
  final List<String> allFonts;
  final String currentFont;
  final ValueChanged<String> onSelected;
  const _FontPickerDialog({required this.allFonts, required this.currentFont, required this.onSelected});

  @override
  State<_FontPickerDialog> createState() => _FontPickerDialogState();
}

class _FontPickerDialogState extends State<_FontPickerDialog> {
  String _query = '';
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController();
    // Scroll to current font after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final idx = _filtered.indexOf(widget.currentFont);
      if (idx >= 0) _scroll.animateTo(idx * 44.0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() { _scroll.dispose(); super.dispose(); }

  List<String> get _filtered => widget.allFonts.where((f) => f.toLowerCase().contains(_query.toLowerCase())).toList();

  @override
  Widget build(BuildContext context) {
    final fonts = _filtered;
    return Dialog(
      backgroundColor: LumenColors.surfaceElevatedDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Container(
        width: 320, height: 520,
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            const Text('Font Family', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
            const Spacer(),
            InkWell(onTap: () => Navigator.pop(context), child: const Icon(Icons.close_rounded, color: Colors.white38, size: 18)),
          ]),
          const SizedBox(height: 10),
          TextField(
            autofocus: true,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search ${widget.allFonts.length} fonts…',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded, color: Colors.white38, size: 16),
              filled: true, fillColor: Colors.black38,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide.none),
              isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 8),
          Text('${fonts.length} fonts', style: const TextStyle(color: Colors.white24, fontSize: 11)),
          const SizedBox(height: 4),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              itemCount: fonts.length,
              itemExtent: 44,
              itemBuilder: (ctx, i) {
                final f = fonts[i];
                final isSelected = f == widget.currentFont;
                String? resolvedFamily;
                try { resolvedFamily = GoogleFonts.getFont(f).fontFamily; } catch (_) {}
                return InkWell(
                  onTap: () => widget.onSelected(f),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: isSelected ? LumenColors.accentBlue.withOpacity(0.2) : Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Row(children: [
                      if (isSelected) const Icon(Icons.check_rounded, color: LumenColors.accentBlue, size: 14),
                      if (isSelected) const SizedBox(width: 6),
                      Expanded(child: Text(f,
                          style: TextStyle(
                            color: isSelected ? Colors.white : Colors.white70,
                            fontSize: 14,
                            fontFamily: resolvedFamily,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ))),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

// =============================================================================
// SECTION 11: PAINTERS
// =============================================================================

class _CheckerPainter extends CustomPainter {
  final double tileSize;
  const _CheckerPainter({this.tileSize = 8});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final cols = (size.width / tileSize).ceil();
    final rows = (size.height / tileSize).ceil();
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        paint.color = (r + c) % 2 == 0 ? const Color(0xFF888888) : const Color(0xFFCCCCCC);
        canvas.drawRect(Rect.fromLTWH(c * tileSize, r * tileSize, tileSize, tileSize), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lumen_design/lumen_design.dart';
import '../controllers/worship_controllers.dart';

class PresentationStyleToolbar extends ConsumerWidget {
  const PresentationStyleToolbar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fontName = ref.watch(presentationFontProvider);
    final fontSize = ref.watch(presentationFontSizeProvider);
    final fontColor = Color(ref.watch(presentationFontColorProvider));

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Font Selector (Your existing logic goes in onTap)
        _buildToolButton(
          icon: Icons.font_download_rounded,
          label: fontName,
          onTap: () { /* Your existing font picker logic */ },
        ),
        const SizedBox(width: 8),

        // 2. Font Size Adjuster
        Container(
          height: 32,
          decoration: BoxDecoration(
            color: LumenColors.surfaceDark,
            border: Border.all(color: Colors.white10),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove, color: Colors.white70, size: 14),
                onPressed: () => ref.read(presentationFontSizeProvider.notifier).update((s) => (s - 4).clamp(20.0, 300.0)),
              ),
              Text('${fontSize.toInt()}', style: const TextStyle(color: Colors.white, fontSize: 12)),
              IconButton(
                icon: const Icon(Icons.add, color: Colors.white70, size: 14),
                onPressed: () => ref.read(presentationFontSizeProvider.notifier).update((s) => (s + 4).clamp(20.0, 300.0)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),

        // 3. Color Picker
        _buildToolButton(
          icon: Icons.format_color_text_rounded,
          iconColor: fontColor,
          label: '',
          onTap: () => _showColorPicker(context, ref),
        ),
        const SizedBox(width: 8),

        // 4. Drop Shadow Controller
        _buildToolButton(
          icon: Icons.layers_rounded,
          label: 'Shadow',
          onTap: () => _showShadowController(context, ref),
        ),
      ],
    );
  }

  Widget _buildToolButton({required IconData icon, required String label, required VoidCallback onTap, Color? iconColor}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 32,
        padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 8 : 12),
        decoration: BoxDecoration(
          color: LumenColors.surfaceDark,
          border: Border.all(color: Colors.white10),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor ?? LumenColors.accentBlue, size: 14),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 6),
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]
          ],
        ),
      ),
    );
  }

  void _showColorPicker(BuildContext context, WidgetRef ref) {
    final colors = [0xFFFFFFFF, 0xFF000000, 0xFFF44336, 0xFF4CAF50, 0xFF2196F3, 0xFFFFEB3B, 0xFFFF9800, 0xFF9C27B0];
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumenColors.surfaceElevatedDark,
        title: const Text('Text Color', style: TextStyle(color: Colors.white, fontSize: 14)),
        content: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: colors.map((c) => InkWell(
            onTap: () {
              ref.read(presentationFontColorProvider.notifier).state = c;
              Navigator.pop(context);
            },
            child: Container(width: 32, height: 32, decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle, border: Border.all(color: Colors.white24))),
          )).toList(),
        ),
      ),
    );
  }

  void _showShadowController(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: LumenColors.surfaceElevatedDark,
        title: const Text('Drop Shadow Intensity', style: TextStyle(color: Colors.white, fontSize: 14)),
        content: SizedBox(
          width: 250,
          child: Consumer(
            builder: (context, ref, child) {
              final val = ref.watch(presentationShadowIntensityProvider);
              return Slider(
                value: val,
                min: 0.0,
                max: 2.0,
                activeColor: LumenColors.accentBlue,
                onChanged: (newVal) => ref.read(presentationShadowIntensityProvider.notifier).state = newVal,
              );
            },
          ),
        ),
      ),
    );
  }
}
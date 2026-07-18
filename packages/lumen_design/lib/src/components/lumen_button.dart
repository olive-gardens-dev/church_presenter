import 'package:flutter/material.dart';
import '../tokens/lumen_colors.dart';
import '../tokens/lumen_typography.dart';

enum LumenButtonVariant { primary, secondary, ghost }

/// The core interactive button for the Lumen Design System.
/// Enforces a strict 10px border radius and calm elevation.
class LumenButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final LumenButtonVariant variant;
  final bool isDestructive;
  final bool isLoading;

  const LumenButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.variant = LumenButtonVariant.primary,
    this.isDestructive = false,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Determine colors based on variant and destructive state
    Color backgroundColor;
    Color foregroundColor;
    Color borderColor = Colors.transparent;

    switch (variant) {
      case LumenButtonVariant.primary:
        backgroundColor = isDestructive
            ? LumenColors.danger
            : theme.colorScheme.primary;
        foregroundColor = Colors.white;
        break;
      case LumenButtonVariant.secondary:
        backgroundColor = isDark
            ? Colors.white.withOpacity(0.1)
            : Colors.black.withOpacity(0.05);
        foregroundColor = isDestructive
            ? LumenColors.danger
            : theme.textTheme.bodyLarge!.color!;
        borderColor = isDark
            ? Colors.white.withOpacity(0.15)
            : Colors.black.withOpacity(0.1);
        break;
      case LumenButtonVariant.ghost:
        backgroundColor = Colors.transparent;
        foregroundColor = isDestructive
            ? LumenColors.danger
            : theme.textTheme.bodyLarge!.color!;
        break;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 150), // Fast, subtle animation
      child: Material(
        color: backgroundColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.0), // Strict 10px radius
          side: BorderSide(color: borderColor, width: 1),
        ),
        child: InkWell(
          onTap: isLoading ? null : onPressed,
          borderRadius: BorderRadius.circular(10.0),
          hoverColor: foregroundColor.withOpacity(0.05),
          highlightColor: foregroundColor.withOpacity(0.1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isLoading) ...[
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else if (icon != null) ...[
                  Icon(icon, size: 18, color: foregroundColor),
                  const SizedBox(width: 8),
                ],
                Text(
                  label,
                  style: LumenTypography.body.copyWith(
                    color: foregroundColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
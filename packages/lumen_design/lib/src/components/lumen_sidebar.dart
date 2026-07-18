import 'package:flutter/material.dart';
import 'lumen_glass_card.dart';
import '../tokens/lumen_typography.dart';

class LumenSidebarItem {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isSelected;

  const LumenSidebarItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isSelected = false,
  });
}

/// The Liquid Glass navigation sidebar for Desktop/Web.
class LumenSidebar extends StatelessWidget {
  final List<LumenSidebarItem> items;
  final Widget? bottomWidget;

  const LumenSidebar({
    super.key,
    required this.items,
    this.bottomWidget,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return LumenGlassCard(
      width: 260, // Fixed width for desktop navigation
      // Override default padding for edge-to-edge items
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo / Header Area
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Text(
                  'Presenter',
                  style: LumenTypography.heading.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Navigation Items
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4.0),
                  child: Material(
                    color: item.isSelected
                        ? (isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05))
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    child: InkWell(
                      onTap: item.onTap,
                      borderRadius: BorderRadius.circular(10),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                        child: Row(
                          children: [
                            Icon(
                              item.icon,
                              size: 20,
                              color: item.isSelected
                                  ? theme.colorScheme.primary
                                  : theme.textTheme.bodyLarge!.color!.withOpacity(0.7),
                            ),
                            const SizedBox(width: 16),
                            Text(
                              item.label,
                              style: LumenTypography.body.copyWith(
                                fontWeight: item.isSelected ? FontWeight.w600 : FontWeight.w400,
                                color: item.isSelected
                                    ? theme.textTheme.bodyLarge!.color
                                    : theme.textTheme.bodyLarge!.color!.withOpacity(0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Optional Bottom Area (e.g., Settings, User Profile)
          if (bottomWidget != null) ...[
            const Divider(height: 1, color: Colors.white10),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: bottomWidget,
            ),
          ],
        ],
      ),
    );
  }
}
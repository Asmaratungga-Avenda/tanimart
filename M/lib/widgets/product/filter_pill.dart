import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../motion/spring_press.dart';

/// Chip filter bulat (kategori / status). Warna mengikuti tema.
class FilterPill extends StatelessWidget {
  const FilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.imageAsset,
    this.background,
    this.foreground,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? imageAsset;
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bg = selected ? p.brand : (background ?? p.card);
    final fg = selected ? p.onBrand : (foreground ?? p.textSecondary);
    return SpringPress(
      scale: 0.94,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: AnimatedContainer(
          duration: AppMotion.interaction,
          curve: AppMotion.springCurve,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected
                  ? p.brand
                  : (foreground?.withValues(alpha: 0.16) ?? p.border),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg - 2,
                  vertical: AppSpacing.sm + 1,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (imageAsset != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Image.asset(
                          imageAsset!,
                          width: 18,
                          height: 18,
                          fit: BoxFit.contain,
                          cacheWidth: 72,
                          filterQuality: FilterQuality.medium,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => Icon(
                            icon ?? Icons.category_rounded,
                            size: 16,
                            color: fg,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ] else if (icon != null) ...[
                      Icon(icon, size: 16, color: fg),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fg,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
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
}

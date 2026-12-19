import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/category_icon.dart';
import 'motion/spring_press.dart';

/// Ubin kategori di beranda: ikon Material di dalam kotak berwarna pastel
/// dengan label di bawahnya. Tidak memakai foto/gambar produk sebagai ikon.
/// Saat dipilih, ubin memakai hijau tua penuh.
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final tone = categoryTone(context, label);
    final background = selected ? p.brand : tone.background;
    final foreground = selected ? p.onBrand : tone.foreground;

    return SizedBox(
      width: 78,
      child: SpringPress(
        scale: 0.94,
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md + 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: AppMotion.interaction,
                  curve: AppMotion.springCurve,
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: background,
                    borderRadius: BorderRadius.circular(AppRadius.md + 4),
                    border: Border.all(
                      color: selected
                          ? p.brand
                          : tone.foreground.withValues(alpha: 0.14),
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: foreground, size: 30),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  label,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(
                    fontSize: 11,
                    height: 1.2,
                    color: selected ? p.brandText : p.textSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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

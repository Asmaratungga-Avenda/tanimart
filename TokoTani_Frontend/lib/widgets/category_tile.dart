import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import 'motion/spring_press.dart';
import 'product_image.dart';

/// Warna pastel bergilang untuk ubin kategori. Indeks berasal dari urutan
/// kategori di server sehingga warna tetap konsisten selama urutan sama.
Color categoryTint(BuildContext context, int index) {
  if (Theme.of(context).brightness == Brightness.dark) {
    return context.palette.sunken;
  }
  const tints = <Color>[
    Color(0xFFFDE3CF),
    Color(0xFFF8EDCB),
    Color(0xFFE3F0FB),
    Color(0xFFF1E6F8),
    Color(0xFFDFF2EE),
    Color(0xFFFDE8E4),
  ];
  return tints[index.abs() % tints.length];
}

/// Ubin kategori di beranda: gambar atau ikon di dalam kotak pastel dengan
/// label di bawahnya. Saat dipilih, ubin memakai hijau tua penuh.
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.imageUrl,
    this.selected = false,
    this.tint,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? imageUrl;
  final bool selected;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final background = selected ? p.brand : (tint ?? p.sunken);
    final foreground = selected ? p.onBrand : p.brandText;
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;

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
                      color: selected ? p.brand : p.border,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: hasImage
                      ? ProductImage(
                          url: imageUrl,
                          cacheWidth: 180,
                          fit: BoxFit.cover,
                        )
                      : Icon(icon, color: foreground, size: 28),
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

import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../motion/spring_press.dart';

/// Baris pilihan bergaya radio (kurir, metode pembayaran).
class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.icon,
    this.leading,
  });

  final String title;
  final String? subtitle;
  final String? trailing;
  final IconData? icon;
  final Widget? leading;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final semanticLabel = [
      title,
      if (subtitle != null && subtitle!.isNotEmpty) subtitle!,
    ].join(', ');

    return SpringPress(
      scale: 0.985,
      child: Semantics(
        button: true,
        selected: selected,
        label: semanticLabel,
        hint: selected ? 'Dipilih' : 'Ketuk untuk memilih',
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: AppMotion.interaction,
          curve: AppMotion.standard,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: selected ? p.brandSoft : p.sunken,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: selected ? p.brand : p.border,
              width: selected ? 1.2 : 1,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: 12),
                    ] else if (icon != null) ...[
                      Icon(
                        icon,
                        color: selected ? p.brandText : p.textSecondary,
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: text.titleSmall?.copyWith(
                              color: selected ? p.brandText : p.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              subtitle!,
                              style: text.bodySmall?.copyWith(
                                color: p.textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        trailing!,
                        style: text.titleSmall?.copyWith(
                          color: selected ? p.brandText : p.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    const SizedBox(width: 10),
                    AnimatedContainer(
                      duration: AppMotion.interaction,
                      curve: AppMotion.springCurve,
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected ? p.brand : Colors.transparent,
                        border: Border.all(
                          color: selected
                              ? p.brand
                              : p.textSecondary.withValues(alpha: 0.45),
                          width: 1.5,
                        ),
                      ),
                      child: AnimatedSwitcher(
                        duration: AppMotion.micro,
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: selected
                            ? Icon(
                                Icons.check_rounded,
                                key: const ValueKey<String>('checked'),
                                size: 15,
                                color: p.onBrand,
                              )
                            : const SizedBox.shrink(
                                key: ValueKey<String>('empty'),
                              ),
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

import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// Kotak centang bulat untuk pemilihan produk di keranjang. Ukurannya cukup
/// besar untuk disentuh, tetapi tetap tenang agar foto produk dominan.
class SelectCheckbox extends StatelessWidget {
  const SelectCheckbox({
    super.key,
    required this.selected,
    required this.onTap,
    this.enabled = true,
    this.label,
    this.size = 24,
  });

  final bool selected;
  final VoidCallback onTap;
  final bool enabled;
  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final active = enabled;
    return Semantics(
      checked: selected,
      enabled: enabled,
      label: label,
      child: InkResponse(
        onTap: active ? onTap : null,
        radius: size,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: AppMotion.micro,
          curve: AppMotion.springCurve,
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected
                ? p.brand
                : active
                ? p.card
                : p.sunken,
            border: Border.all(
              color: selected
                  ? p.brand
                  : active
                  ? p.textSecondary.withValues(alpha: 0.5)
                  : p.border,
              width: 1.6,
            ),
          ),
          child: AnimatedSwitcher(
            duration: AppMotion.micro,
            switchInCurve: AppMotion.springCurve,
            switchOutCurve: AppMotion.exitCurve,
            transitionBuilder: (child, animation) =>
                ScaleTransition(scale: animation, child: child),
            child: selected
                ? Icon(
                    Icons.check_rounded,
                    key: const ValueKey<String>('checked'),
                    size: size * 0.68,
                    color: p.onBrand,
                  )
                : const SizedBox.shrink(key: ValueKey<String>('empty')),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/bank_brand.dart';
import '../motion/spring_press.dart';

/// Wordmark bank berbasis tipografi. Tidak memakai logo raster agar tetap tajam
/// di semua kerapatan layar dan tetap terbaca pada mode gelap.
class BankWordmark extends StatelessWidget {
  const BankWordmark({
    super.key,
    required this.code,
    this.name,
    this.compact = false,
  });

  final String code;
  final String? name;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final brightness = Theme.of(context).brightness;
    final brand = BankBrand.of(code);
    final accent = brand?.accent(brightness) ?? p.textPrimary;
    final background = brand?.soft(brightness) ?? p.neutralSoft;
    final border = brand == null ? p.border : accent.withValues(alpha: 0.24);
    final label = (name?.trim().isNotEmpty ?? false)
        ? name!.trim()
        : brand?.name ?? code.trim().toUpperCase();
    final fontSize = label.length <= 3
        ? 15.0
        : label.length <= 6
        ? 12.0
        : 10.5;

    return Container(
      width: compact ? 50 : 58,
      height: compact ? 34 : 38,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: accent,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
          if (brand?.stripe != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(height: 3, color: brand!.stripe),
            ),
        ],
      ),
    );
  }
}

/// Baris pilihan bank di dalam daftar berkelompok.
class BankOptionTile extends StatelessWidget {
  const BankOptionTile({
    super.key,
    required this.code,
    required this.name,
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final String code;
  final String name;
  final String type;
  final bool selected;
  final VoidCallback onTap;

  String get _hint {
    final normalized = type.toLowerCase();
    if (normalized.contains('bill')) return 'Biller Code & Bill Key';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final subtitle = [
      if (type.trim().isNotEmpty) type.trim(),
      if (_hint.isNotEmpty) _hint,
    ].join(' · ');

    return SpringPress(
      scale: 0.99,
      child: Semantics(
        button: true,
        selected: selected,
        label: '$name, ${type.trim().isEmpty ? 'Transfer bank' : type.trim()}',
        hint: selected ? 'Dipilih' : 'Ketuk untuk memilih $name',
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: AnimatedContainer(
              duration: AppMotion.interaction,
              curve: AppMotion.standard,
              color: selected ? p.brandSoft : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  BankWordmark(code: code, name: name),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            color: selected ? p.brandText : p.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: p.textSecondary,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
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
    );
  }
}

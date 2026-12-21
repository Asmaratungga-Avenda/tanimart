import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';

/// Kontainer bagian halaman profil: judul kecil, kolom isi, dan pembatas
/// bawah. Digunakan untuk kelompok Tampilan, Aktivitas, dan Tema.
class ProfilSection extends StatelessWidget {
  const ProfilSection({
    super.key,
    required this.title,
    required this.child,
    this.divider = true,
  });

  final String title;
  final Widget child;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: BrandColors.lime,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              title,
              style: text.labelMedium?.copyWith(
                color: p.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        child,
        if (divider) ...[
          const SizedBox(height: AppSpacing.xxl),
        ],
      ],
    );
  }
}

/// Lencana lingkaran huruf awal untuk header profil.
class ProfilInitialChip extends StatelessWidget {
  const ProfilInitialChip({
    super.key,
    required this.initial,
    this.size = 66,
  });

  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.brand,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: text.headlineSmall?.copyWith(
          color: p.onBrand,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

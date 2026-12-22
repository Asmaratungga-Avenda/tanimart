import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';

/// Header bagian profil dengan ikon informasi dan judul bagian.
class ProfilSectionHeader extends StatelessWidget {
  const ProfilSectionHeader({
    super.key,
    required this.title,
    this.withInfoIcon = true,
  });

  final String title;
  final bool withInfoIcon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          if (withInfoIcon) ...[
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: p.infoSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                Icons.info_outline_rounded,
                size: 14,
                color: p.info,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Text(
            title,
            style: text.titleMedium?.copyWith(
              color: p.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

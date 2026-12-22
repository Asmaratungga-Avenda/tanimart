import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../motion/spring_press.dart';
import '../../core/utils/ui.dart';

/// Baris User ID dengan tombol salin ke clipboard dan feedback snackbar.
class ProfilUserIdRow extends StatelessWidget {
  const ProfilUserIdRow({
    super.key,
    required this.userId,
    this.onCopy,
  });

  final int? userId;
  final VoidCallback? onCopy;

  Future<void> _handleCopy(BuildContext context) async {
    final value = userId != null ? '$userId' : '';
    if (value.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: value));
    onCopy?.call();
    if (context.mounted) {
      showAppSnack(
        context,
        'User ID disalin ke clipboard',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final value = userId != null ? '$userId' : '-';

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.sunken,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(
              Icons.badge_outlined,
              size: 18,
              color: Colors.transparent,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'User ID',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(
                    color: p.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SpringPress(
            scale: 0.94,
            child: InkWell(
              onTap: () => _handleCopy(context),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(
                  Icons.copy_rounded,
                  size: AppIconSize.sm,
                  color: p.brandText,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

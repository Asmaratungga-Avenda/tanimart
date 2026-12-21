import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../providers/theme_provider.dart';
import '../app/app_card.dart';

class ProfilNotificationSwitch extends StatelessWidget {
  const ProfilNotificationSwitch({
    super.key,
    required this.enabled,
    required this.onChanged,
  });

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final mode = context.select<ThemeProvider, ThemeMode>((t) => t.mode);
    final modeLabel = switch (mode) {
      ThemeMode.light => 'Terang',
      ThemeMode.dark => 'Gelap',
      ThemeMode.system => 'Sistem',
    };

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: p.brandSoft,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Icon(
              Icons.notifications_none_rounded,
              size: AppIconSize.md,
              color: p.brandText,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Notifikasi push', style: text.titleSmall),
                const SizedBox(height: 1),
                Text(
                  enabled
                      ? 'Aktif · mengikuti tema $modeLabel'
                      : 'Nonaktif · mengikuti tema $modeLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall?.copyWith(color: p.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Switch(
            value: enabled,
            onChanged: onChanged,
            activeThumbColor: p.brand,
          ),
        ],
      ),
    );
  }
}

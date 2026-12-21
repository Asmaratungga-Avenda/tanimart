import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../app/app_card.dart';
import '../motion/spring_press.dart';

/// Baris menu aktivitas: ikon, judul, subtitel, dan chevron kanan.
class ProfilActivityRow extends StatelessWidget {
  const ProfilActivityRow({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return SpringPress(
      scale: 0.985,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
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
                child: Icon(icon, size: AppIconSize.md, color: p.brandText),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: p.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Divider horizontal dengan indent agar ikon di kiri tidak terpotong.
class ProfilDivider extends StatelessWidget {
  const ProfilDivider({super.key, this.indent = 60});

  final double indent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Divider(height: 1, indent: indent, color: p.border);
  }
}

String profilLastLogin(Map<String, dynamic>? user) {
  final raw =
      user?['last_login_at'] ?? user?['last_login'] ?? user?['lastLogin'];
  final value = raw?.toString().trim() ?? '';
  return value.isEmpty ? 'Belum tercatat' : value;
}

String profilDeviceLabel(TargetPlatform platform) => switch (platform) {
  TargetPlatform.android => 'Android',
  TargetPlatform.iOS => 'iOS',
  TargetPlatform.windows => 'Windows',
  TargetPlatform.macOS => 'macOS',
  TargetPlatform.linux => 'Linux',
  TargetPlatform.fuchsia => 'Fuchsia',
};

class ProfilActivityDetails extends StatelessWidget {
  const ProfilActivityDetails({
    super.key,
    required this.lastLogin,
    required this.device,
    required this.onEndSession,
  });

  final String lastLogin;
  final String device;
  final VoidCallback onEndSession;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.history_rounded,
                size: AppIconSize.md,
                color: p.brandText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Aktivitas terakhir',
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _ProfilDetailLine(
            icon: Icons.login_rounded,
            label: 'Masuk terakhir',
            value: lastLogin,
          ),
          const SizedBox(height: AppSpacing.sm),
          _ProfilDetailLine(
            icon: Icons.devices_other_rounded,
            label: 'Perangkat',
            value: device,
          ),
          const SizedBox(height: AppSpacing.md),
          const ProfilDivider(indent: 0),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onEndSession,
              style: OutlinedButton.styleFrom(
                foregroundColor: p.danger,
                side: BorderSide(color: p.dangerSoft),
                backgroundColor: p.dangerSoft,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
              ),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Akhiri sesi ini'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfilDetailLine extends StatelessWidget {
  const _ProfilDetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Row(
      children: [
        Icon(icon, size: AppIconSize.sm, color: p.textMuted),
        const SizedBox(width: AppSpacing.sm),
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: text.bodySmall?.copyWith(color: p.textMuted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: text.bodySmall?.copyWith(
              color: p.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../motion/spring_press.dart';

typedef ProfilAccentOption = ({String label, String hex, Color color});

const List<ProfilAccentOption> profilAccentOptions = [
  (label: 'Daun', hex: '#17512E', color: BrandColors.primary),
  (label: 'Segar', hex: '#3F8A4C', color: BrandColors.secondary),
  (label: 'Lime', hex: '#D2F05F', color: BrandColors.lime),
  (label: 'Tua', hex: '#0F3D22', color: BrandColors.deep),
];

String profilThemeModeLabel(ThemeMode mode) => switch (mode) {
  ThemeMode.light => 'Terang',
  ThemeMode.dark => 'Gelap',
  ThemeMode.system => 'Sistem',
};

IconData profilThemeModeIcon(ThemeMode mode) => switch (mode) {
  ThemeMode.light => Icons.light_mode_rounded,
  ThemeMode.dark => Icons.dark_mode_rounded,
  ThemeMode.system => Icons.brightness_auto_rounded,
};

class ProfilThemeRow extends StatefulWidget {
  const ProfilThemeRow({
    super.key,
    required this.themeMode,
    required this.onChanged,
    this.selectedAccent,
    this.onAccentChanged,
    this.showCurrentTheme = true,
    this.showModeSelector = true,
    this.showAccentSelector = true,
  });

  final ThemeMode themeMode;

  final void Function(ThemeMode) onChanged;
  final String? selectedAccent;
  final ValueChanged<String>? onAccentChanged;
  final bool showCurrentTheme;
  final bool showModeSelector;
  final bool showAccentSelector;

  @override
  State<ProfilThemeRow> createState() => _ProfilThemeRowState();
}

class _ProfilThemeRowState extends State<ProfilThemeRow> {
  String? _localAccent;

  String get _accent =>
      widget.selectedAccent ?? _localAccent ?? profilAccentOptions.first.hex;

  void _selectAccent(String hex) {
    setState(() => _localAccent = hex);
    widget.onAccentChanged?.call(hex);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return SpringPress(
      scale: 0.985,
      child: AppCardProfil(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Mode warna aplikasi', style: text.titleSmall),
            const SizedBox(height: 2),
            Text(
              'Ikuti sistem atau pilih sendiri.',
              style: text.bodySmall?.copyWith(color: p.textMuted),
            ),
            if (widget.showCurrentTheme) ...[
              const SizedBox(height: AppSpacing.md),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(
                  children: [
                    Icon(
                      profilThemeModeIcon(widget.themeMode),
                      size: AppIconSize.md,
                      color: p.brandText,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Tema saat ini: ${profilThemeModeLabel(widget.themeMode)}',
                        style: text.bodyMedium?.copyWith(
                          color: p.brandText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (widget.showModeSelector) ...[
              const SizedBox(height: AppSpacing.md),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  selectedBackgroundColor: p.brandSoft,
                  selectedForegroundColor: p.brandText,
                  foregroundColor: p.textSecondary,
                  side: BorderSide(color: p.border),
                ),
                segments: const [
                  ButtonSegment(value: ThemeMode.light, label: Text('Terang')),
                  ButtonSegment(value: ThemeMode.dark, label: Text('Gelap')),
                  ButtonSegment(value: ThemeMode.system, label: Text('Sistem')),
                ],
                selected: {widget.themeMode},
                onSelectionChanged: (selection) =>
                    widget.onChanged(selection.first),
              ),
            ],
            if (widget.showAccentSelector) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Warna aksen',
                style: text.labelMedium?.copyWith(
                  color: p.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final option in profilAccentOptions)
                    SpringPress(
                      scale: 0.94,
                      child: InkWell(
                        onTap: () => _selectAccent(option.hex),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: option.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _accent == option.hex
                                  ? p.textPrimary
                                  : p.border,
                              width: _accent == option.hex ? 2.5 : 1,
                            ),
                          ),
                          child: _accent == option.hex
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: option.color.computeLuminance() > 0.5
                                      ? Colors.black
                                      : Colors.white,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kartu konten profil tanpa padding eksternal (dikelola caller).
class AppCardProfil extends StatelessWidget {
  const AppCardProfil({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(AppSpacing.md),
          child: child,
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';

/// Satu-satunya sumber logo resmi TaniMart.
class LogoAssets {
  const LogoAssets._();

  static const String full = 'assets/images/tanimart_logo.png';
}

/// Logo resmi TaniMart dari aset lokal. Tidak digambar ulang memakai teks,
/// emoji, atau ikon pengganti.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.size = 36,
    this.showWordmark = true,
    this.full = false,
  });

  /// Tinggi logo; lebar mengikuti rasio aspek aset.
  final double size;
  final bool showWordmark;

  /// true: hanya logo (Splash). false: logo dengan nama aplikasi di sampingnya.
  final bool full;

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      LogoAssets.full,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      gaplessPlayback: true,
    );
    if (full || !showWordmark) return logo;

    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        logo,
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Tani',
                    style: TextStyle(color: p.textPrimary),
                  ),
                  TextSpan(
                    text: 'Mart',
                    style: TextStyle(color: p.brandText),
                  ),
                ],
              ),
              maxLines: 1,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: (size * 0.52).clamp(13, 28),
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Judul AppBar utama yang memakai logo resmi di samping teks halaman.
class AppBarBrandTitle extends StatelessWidget {
  const AppBarBrandTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AppLogo(size: 26, showWordmark: false),
        const SizedBox(width: 8),
        Flexible(
          child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

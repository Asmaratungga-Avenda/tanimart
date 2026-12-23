import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../core/config/api_config.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';

/// Foto produk: memakai aset lokal lebih dulu (cepat dan tetap tampil saat
/// offline / mobile debugging), lalu jatuh ke gambar jaringan Laravel bila
/// aset tidak tersedia. Bila keduanya kosong atau gagal, area kosong
/// ditampilkan tanpa placeholder ikon.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.url,
    this.assetPath,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.cacheWidth = 480,
    this.height,
    this.width,
    this.heroTag,
    this.fallback,
  });

  final String? url;
  final String? assetPath;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final int cacheWidth;
  final double? height;
  final double? width;

  /// Tag Hero unik. Bila diisi, foto ini menjadi sumber/tujuan transisi Hero
  /// dari daftar produk ke halaman detail.
  final Object? heroTag;

  /// Widget pengganti saat gambar kosong atau gagal dimuat (mis. inisial
  /// pengguna pada avatar). Bila tidak diisi, area kosong transparan.
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final resolved = ApiConfig.resolveMedia(url);
    final local = assetPath;
    final hasNetwork = resolved != null && resolved.isNotEmpty;

    Widget image;
    if (local != null && local.isNotEmpty) {
      image = Image.asset(
        local,
        fit: fit,
        width: width,
        height: height,
        cacheWidth: cacheWidth,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        errorBuilder: (context, _, _) =>
            hasNetwork ? _network(context, resolved) : _empty(context),
      );
    } else if (hasNetwork) {
      image = _network(context, resolved);
    } else {
      image = _empty(context);
    }

    if (borderRadius != null) {
      image = ClipRRect(borderRadius: borderRadius!, child: image);
    }
    if (heroTag != null) {
      image = Hero(
        tag: heroTag!,
        // Foto sudah berada dalam bingkai yang sama di kedua halaman; tidak
        // perlu bayangan tambahan saat terbang.
        child: image,
      );
    }
    return image;
  }

  Widget _network(BuildContext context, String resolved) {
    return CachedNetworkImage(
      imageUrl: resolved,
      fit: fit,
      width: width,
      height: height,
      memCacheWidth: cacheWidth,
      fadeInDuration: AppMotion.enabled(context)
          ? AppMotion.micro
          : Duration.zero,
      placeholder: (context, _) => _skeleton(context),
      errorWidget: (context, _, _) => _empty(context),
    );
  }

  Widget _skeleton(BuildContext context) {
    final p = context.palette;
    return ColoredBox(color: p.neutralSoft);
  }

  /// Area kosong dibuat transparan agar latar dari induk (ubin pastel kartu
  /// produk) tetap terlihat saat foto belum tersedia.
  Widget _empty(BuildContext context) {
    return fallback ?? const SizedBox.expand();
  }
}

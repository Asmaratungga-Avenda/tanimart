import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/config/api_config.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';

/// Foto produk dari backend Laravel. Hanya memuat gambar jaringan —
/// tidak ada fallback ikon atau placeholder gambar. Bila URL kosong
/// atau gagal muat, area kosong (tidak ada gambar) ditampilkan.
class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.cacheWidth = 480,
    this.height,
    this.width,
    this.heroTag,
  });

  final String? url;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final int cacheWidth;
  final double? height;
  final double? width;

  /// Tag Hero unik. Bila diisi, foto ini menjadi sumber/tujuan transisi Hero
  /// dari daftar produk ke halaman detail.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final resolved = ApiConfig.resolveMedia(url);

    Widget image;
    if (resolved == null || resolved.isEmpty) {
      image = _empty(context);
    } else {
      image = CachedNetworkImage(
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

  Widget _skeleton(BuildContext context) {
    final p = context.palette;
    return ColoredBox(color: p.neutralSoft);
  }

  /// Area kosong dibuat transparan agar latar dari induk (ubin pastel kartu
  /// produk) tetap terlihat saat foto belum tersedia.
  Widget _empty(BuildContext context) {
    return const SizedBox.expand();
  }
}

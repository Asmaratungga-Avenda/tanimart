import 'package:flutter/widgets.dart';

import '../core/config/api_config.dart';
import '../core/utils/category_icon.dart';

class ProductAssetHelper {
  static const String _base = 'assets/images/categories';
  static const String _logo = 'assets/images/tanimart_logo.png';

  static const Map<String, String> _bySlug = {
    // biji_bijian
    'beras-putih-premium': '$_base/biji_bijian/Produk/beras-pandan-wangi.png',
    'beras-pandan-wangi': '$_base/biji_bijian/Produk/beras-pandan-wangi.png',
    'jagung-pipil': '$_base/biji_bijian/Produk/jagung-pipil.png',
    // buah_segar
    'jeruk-manis': '$_base/buah_segar/Produk/jeruk-manis.png',
    'mangga-harum-manis': '$_base/buah_segar/Produk/mangga-harum-manis.png',
    'pisang-ambon': '$_base/buah_segar/Produk/pisang-ambon.png',
    // bumbu_dapur
    'bawang-merah-brebes': '$_base/bumbu_dapur/Produk/bawang-merah.png',
    'bawang-merah': '$_base/bumbu_dapur/Produk/bawang-merah.png',
    'bawang-putih': '$_base/bumbu_dapur/Produk/bawang-putih.png',
    'cabai-rawit-merah': '$_base/bumbu_dapur/Produk/cabai-rawit-merah.png',
    // kebutuhan-kebun
    'pupuk-kompos-organik':
        '$_base/kebutuhan-kebun/Produk/pupuk-kompos-organik.png',
    // sayuran_segar
    'bayam-hijau-segar': '$_base/sayuran_segar/Produk/bayam-hijau.png',
    'kangkung-darat': '$_base/sayuran_segar/Produk/kangkung.png',
    'tomat-merah-organik': '$_base/sayuran_segar/Produk/tomat-merah.png',
    'wortel-lokal-segar': '$_base/sayuran_segar/Produk/wortel.png',
    // umbi
    'kentang-dieng': '$_base/umbi/Produk/kentang-dieng.png',
    'singkong': '$_base/umbi/Produk/singkong.png',
  };

  static const Set<String> _knownAssets = {
    '$_base/biji_bijian/biji_bijian.png',
    '$_base/biji_bijian/Produk/beras-pandan-wangi.png',
    '$_base/biji_bijian/Produk/jagung-pipil.png',
    '$_base/buah_segar/buah_segar.png',
    '$_base/buah_segar/produk/jeruk-manis.png',
    '$_base/buah_segar/produk/mangga-harum-manis.png',
    '$_base/buah_segar/produk/pisang-ambon.png',
    '$_base/bumbu_dapur/bumbu_dapur.png',
    '$_base/bumbu_dapur/produk/bawang-merah.png',
    '$_base/bumbu_dapur/produk/bawang-putih.png',
    '$_base/bumbu_dapur/produk/cabai-rawit-merah.png',
    '$_base/kebutuhan-kebun/kebutuhan-kebun.png',
    '$_base/kebutuhan-kebun/produk/pupuk-kompos-organik.png',
    '$_base/sayuran_segar/sayuran_segar.png',
    '$_base/sayuran_segar/produk/bayam-hijau.png',
    '$_base/sayuran_segar/produk/kangkung.png',
    '$_base/sayuran_segar/produk/tomat-merah.png',
    '$_base/sayuran_segar/produk/wortel.png',
    '$_base/umbi/umbi.png',
    '$_base/umbi/produk/kentang-dieng.png',
    '$_base/umbi/produk/singkong.png',
    _logo,
  };

  static String categoryFolder(String? kategori) {
    final k = (kategori ?? '').toLowerCase();
    if (k.contains('biji')) return 'biji_bijian';
    if (k.contains('buah')) return 'buah_segar';
    if (k.contains('bumbu')) return 'bumbu_dapur';
    if (k.contains('kebun') || k.contains('pupuk')) return 'kebutuhan-kebun';
    if (k.contains('umbi')) return 'umbi';
    return 'sayuran_segar';
  }

  static String resolveAsset({
    String? nama,
    String? kategori,
    String? imagePath,
  }) {
    final cleanPath = (imagePath ?? '').trim();

    if (cleanPath.isNotEmpty) {
      final existing = _findExisting(cleanPath);
      if (existing != null) return existing;

      final byFileName = _resolveByFileName(cleanPath, kategori);
      if (byFileName != null) return byFileName;
    }

    final slug = _slugify(nama ?? '');
    final legacy = slug.isEmpty ? null : _bySlug[slug];
    if (legacy != null) {
      final existing = _findExisting(legacy);
      if (existing != null) return existing;
    }

    final byProduct = productAsset(nama ?? '', category: kategori);
    if (byProduct != null) {
      final existing = _findExisting(byProduct);
      if (existing != null) return existing;
    }

    // Jika imagePath dari database tersedia, coba resolusi sebagai network URL
    // sebelum jatuh ke gambar kategori. Setiap produk harus menggunakan gambar
    // sendiri dari database, bukan gambar kategori sebagai fallback utama.
    if (cleanPath.isNotEmpty) {
      final networkUrl = ApiConfig.resolveMedia(cleanPath);
      if (networkUrl != null) return networkUrl;
    }

    // Fallback terakhir ke gambar kategori hanya bila tidak ada imagePath sama sekali.
    final folder = categoryFolder(kategori);
    return _findExisting('$_base/$folder/$folder.png') ?? _logo;
  }

  static String _normalizeAssetPath(String path) {
    var normalized = path.replaceAll('\\', '/');
    normalized = normalized.replaceAll('/produk/', '/Produk/');
    return normalized;
  }

  static String _toggleProductCase(String path) {
    if (path.contains('/Produk/')) {
      return path.replaceAll('/Produk/', '/produk/');
    }
    if (path.contains('/produk/')) {
      return path.replaceAll('/produk/', '/Produk/');
    }
    return path;
  }

  /// Mengembalikan path hanya bila benar-benar ada di bundle (atau dikenal).
  static String? _findExisting(String rawPath) {
    final path = _normalizeAssetPath(rawPath);
    for (final candidate in <String>[path, _toggleProductCase(path)]) {
      if (_knownAssets.contains(candidate)) return candidate;
      final resolved = resolveImageAssetPath(candidate);
      if (resolved != null && resolved != candidate) return resolved;
    }
    return null;
  }

  /// Path lama biasanya menyimpan nama file atau direktori upload. Cocokkan
  /// kembali ke aset lokal dengan nama file yang sama.
  static String? _resolveByFileName(String rawPath, String? kategori) {
    final fileName = rawPath.replaceAll('\\', '/').split('/').last.trim();
    if (fileName.isEmpty || !fileName.contains('.')) return null;

    final folders = <String>{categoryFolder(kategori), ...categoryAssetFolders};
    for (final folder in folders) {
      for (final dir in const ['Produk', 'produk']) {
        final existing = _findExisting('$_base/$folder/$dir/$fileName');
        if (existing != null) return existing;
      }
    }
    return null;
  }

  static Widget buildImage({
    required String? nama,
    required String? kategori,
    String? imagePath,
    BoxFit fit = BoxFit.cover,
    int? cacheWidth,
    double? width,
    double? height,
    Object? heroTag,
  }) {
    final path = resolveAsset(
      nama: nama,
      kategori: kategori,
      imagePath: imagePath,
    );
    final isNetwork = path.startsWith('http://') || path.startsWith('https://');
    Widget image;
    if (isNetwork) {
      image = Image.network(
        path,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) =>
            Image.asset(_logo, width: width, height: height, fit: BoxFit.contain),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return ColoredBox(
            color: const Color(0xFFEEEEEE),
            child: Center(child: child),
          );
        },
      );
    } else {
      image = Image.asset(
        path,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: (_, _, _) =>
            Image.asset(_logo, width: width, height: height, fit: BoxFit.contain),
      );
    }
    if (heroTag != null) {
      image = Hero(tag: heroTag, child: image);
    }
    return image;
  }

  static String _slugify(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-|-$'), '');
}

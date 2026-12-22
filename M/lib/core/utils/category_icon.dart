import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;

import '../theme/app_palette.dart';

/// Ikon kategori berdasarkan kata kunci nama (nama kategori berasal dari API).
/// Seluruh kategori memakai Material Icons, bukan foto atau emoji.
IconData categoryIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('sayur')) return Icons.eco_rounded;
  if (n.contains('buah')) return Icons.local_florist_rounded;
  if (n.contains('bibit') || n.contains('benih') || n.contains('tanaman')) {
    return Icons.spa_rounded;
  }
  if (n.contains('pupuk') || n.contains('kompos')) return Icons.grass_rounded;
  if (n.contains('alat') || n.contains('mesin') || n.contains('perlengkapan')) {
    return Icons.agriculture_outlined;
  }
  if (n.contains('dapur')) return Icons.kitchen_outlined;
  if (n.contains('pangan') ||
      n.contains('beras') ||
      n.contains('sembako') ||
      n.contains('harian') ||
      n.contains('makanan')) {
    return Icons.shopping_basket_rounded;
  }
  if (n.contains('bumbu') || n.contains('rempah')) {
    return Icons.restaurant_rounded;
  }
  return Icons.category_rounded;
}

typedef CategoryTone = ({Color background, Color foreground});

/// Pasangan warna ikon dan latar kategori yang berbeda per jenis namun tetap
/// harmonis dengan palet Fresh Harvest TaniMart, termasuk pada mode gelap.
CategoryTone categoryTone(BuildContext context, String name) {
  final p = context.palette;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final n = name.trim().toLowerCase();

  if (n == 'semua' || n == 'all') {
    return (background: p.brandSoft, foreground: p.brandText);
  }

  int index;
  if (n.contains('sayur')) {
    index = 0;
  } else if (n.contains('buah')) {
    index = 1;
  } else if (n.contains('bibit') ||
      n.contains('benih') ||
      n.contains('tanaman')) {
    index = 2;
  } else if (n.contains('pupuk') || n.contains('kompos')) {
    index = 3;
  } else if (n.contains('alat') ||
      n.contains('mesin') ||
      n.contains('perlengkapan')) {
    index = 4;
  } else if (n.contains('pangan') ||
      n.contains('beras') ||
      n.contains('sembako') ||
      n.contains('harian') ||
      n.contains('makanan')) {
    index = 5;
  } else if (n.contains('bumbu') || n.contains('rempah')) {
    index = 6;
  } else if (n.contains('dapur')) {
    index = 7;
  } else {
    index = n.isEmpty ? 0 : n.codeUnits.fold<int>(0, (a, b) => a + b);
  }

  const light = <({Color background, Color foreground})>[
    (background: Color(0xFFE4F3DD), foreground: Color(0xFF2E6B2C)),
    (background: Color(0xFFFCE7D2), foreground: Color(0xFFA6520D)),
    (background: Color(0xFFDDF2EC), foreground: Color(0xFF146B5E)),
    (background: Color(0xFFF2E8D5), foreground: Color(0xFF745321)),
    (background: Color(0xFFE2ECFA), foreground: Color(0xFF2F5C99)),
    (background: Color(0xFFFBF0C7), foreground: Color(0xFF806000)),
    (background: Color(0xFFF3E4F1), foreground: Color(0xFF7A3D72)),
    (background: Color(0xFFFDE5E2), foreground: Color(0xFFA33A2E)),
  ];
  const dark = <({Color background, Color foreground})>[
    (background: Color(0xFF1E3A25), foreground: Color(0xFF9BE08A)),
    (background: Color(0xFF3B2A18), foreground: Color(0xFFF4B06A)),
    (background: Color(0xFF173733), foreground: Color(0xFF7AD8C8)),
    (background: Color(0xFF362D1E), foreground: Color(0xFFD8B77F)),
    (background: Color(0xFF1B2C42), foreground: Color(0xFF8DB7F0)),
    (background: Color(0xFF3A3216), foreground: Color(0xFFE8CE73)),
    (background: Color(0xFF352235), foreground: Color(0xFFD8A2CF)),
    (background: Color(0xFF3D211E), foreground: Color(0xFFF09A8F)),
  ];
  final palette = isDark ? dark : light;
  return palette[index.abs() % palette.length];
}

const String _categoryAssetRoot = 'assets/images/categories';

const List<String> categoryAssetFolders = [
  'biji_bijian',
  'buah_segar',
  'bumbu_dapur',
  'kebutuhan-kebun',
  'sayuran_segar',
  'umbi',
];

/// Folder aset untuk kategori dari API. Mengembalikan null bila kategori
/// tidak memiliki folder aset lokal.
String? categoryAssetFolder(String name) {
  final n = name.trim().toLowerCase();
  if (n.isEmpty) return null;
  if (n.contains('sayur')) return 'sayuran_segar';
  if (n.contains('buah')) return 'buah_segar';
  if (n.contains('umbi')) return 'umbi';
  if (n.contains('biji') ||
      n.contains('beras') ||
      n.contains('pangan') ||
      n.contains('sembako')) {
    return 'biji_bijian';
  }
  if (n.contains('bumbu') || n.contains('rempah')) return 'bumbu_dapur';
  if (n.contains('kebun') ||
      n.contains('pupuk') ||
      n.contains('kompos') ||
      n.contains('alat') ||
      n.contains('perlengkapan') ||
      n.contains('tani') ||
      n.contains('lainnya')) {
    return 'kebutuhan-kebun';
  }
  if (n.contains('dapur')) return 'bumbu_dapur';
  return null;
}

/// Folder produk pada aset; mengikuti penulisan asli di repositori.
String _productAssetDir(String folder) =>
    folder == 'biji_bijian' ? 'Produk' : 'produk';

String imageAssetSlug(String value) => value
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-+|-+$'), '');

bool _isSupportedImage(String path) {
  final lower = path.toLowerCase();
  return lower.endsWith('.png') ||
      lower.endsWith('.jpg') ||
      lower.endsWith('.jpeg') ||
      lower.endsWith('.webp');
}

/// Indeks aset gambar di `assets/images/categories` yang dimuat dari
/// AssetManifest agar pencocokan nama file tidak sensitif huruf besar/kecil.
class AppImageAssets {
  AppImageAssets._();

  static Map<String, String>? _index;
  static bool _manifestLoaded = false;

  /// Dipanggil sekali dari `main()` sebelum aplikasi tampil.
  static Future<void> load() async {
    if (_manifestLoaded) return;
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final index = <String, String>{};
      for (final key in manifest.listAssets()) {
        if (!key.startsWith('$_categoryAssetRoot/')) continue;
        if (!_isSupportedImage(key)) continue;
        index[key.toLowerCase()] = key;
      }
      _index = index;
    } catch (_) {
      _index = null;
    } finally {
      _manifestLoaded = true;
    }
  }

  static String? _resolve(String path) {
    final index = _index;
    if (index == null) return path;
    return index[path.toLowerCase()];
  }
}

/// Menyelaraskan huruf besar/kecil path dengan aset yang benar-benar dibundle.
String? resolveImageAssetPath(String path) => AppImageAssets._resolve(path);

/// Path aset gambar kategori berdasarkan nama kategori (dari API).
/// Mengembalikan null jika tidak ada aset lokal yang cocok.
String? categoryAsset(String name) {
  final folder = categoryAssetFolder(name);
  if (folder == null) return null;
  return AppImageAssets._resolve('$_categoryAssetRoot/$folder/$folder.png');
}

/// Path aset gambar produk berdasarkan nama dan kategori produk.
/// Bila kategori tidak diberikan, seluruh folder kategori ditelusuri.
String? productAsset(String name, {String? category}) {
  final slug = imageAssetSlug(name);
  if (slug.isEmpty) return null;

  if (category != null && category.trim().isNotEmpty) {
    final folder = categoryAssetFolder(category);
    if (folder == null) return null;
    return AppImageAssets._resolve(
      '$_categoryAssetRoot/$folder/${_productAssetDir(folder)}/$slug.png',
    );
  }

  for (final folder in categoryAssetFolders) {
    final found = AppImageAssets._resolve(
      '$_categoryAssetRoot/$folder/${_productAssetDir(folder)}/$slug.png',
    );
    if (found != null) return found;
  }
  return null;
}

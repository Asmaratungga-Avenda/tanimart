import 'package:flutter/material.dart';

/// Ikon kategori berdasarkan kata kunci nama (nama kategori berasal dari API).
IconData categoryIcon(String name) {
  final n = name.toLowerCase();
  if (n.contains('sayur')) return Icons.eco_outlined;
  if (n.contains('buah')) return Icons.local_florist_outlined;
  if (n.contains('bibit') || n.contains('benih')) return Icons.spa_outlined;
  if (n.contains('pupuk')) return Icons.grass_outlined;
  if (n.contains('alat')) return Icons.agriculture_outlined;
  if (n.contains('pangan') ||
      n.contains('beras') ||
      n.contains('sembako') ||
      n.contains('harian')) {
    return Icons.shopping_basket_outlined;
  }
  if (n.contains('bumbu') || n.contains('rempah')) {
    return Icons.restaurant_outlined;
  }
  return Icons.category_outlined;
}

/// Path aset SVG ikon kategori berdasarkan nama kategori (dari API).
/// Mengembalikan null jika tidak ada aset lokal yang cocok.
String? categoryAsset(String name) {
  final n = name.toLowerCase();
  if (n.contains('sayur')) return 'assets/images/categories/sayuran_segar.svg';
  if (n.contains('buah')) return 'assets/images/categories/buah_segar.svg';
  if (n.contains('umbi')) return 'assets/images/categories/umbi.svg';
  if (n.contains('bumbu') || n.contains('rempah')) {
    return 'assets/images/categories/bumbu_dapur.svg';
  }
  if (n.contains('biji') ||
      n.contains('beras') ||
      n.contains('pangan') ||
      n.contains('sembako')) {
    return 'assets/images/categories/biji_bijian.svg';
  }
  if (n.contains('pupuk') || n.contains('tani') || n.contains('lainnya')) {
    return 'assets/images/categories/hasil_tani_lainnya.svg';
  }
  return null;
}

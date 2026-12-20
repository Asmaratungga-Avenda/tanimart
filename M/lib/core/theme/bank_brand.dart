import 'package:flutter/material.dart';

/// Identitas visual bank mitra pembayaran.
///
/// Warna aksen dipakai hanya pada wordmark dan tidak menggantikan warna merek
/// TaniMart. Nilai Light dan Dark dipisah agar kontras teks tetap terbaca.
@immutable
class BankBrand {
  const BankBrand({
    required this.code,
    required this.name,
    required this.accentLight,
    required this.accentDark,
    required this.softLight,
    required this.softDark,
    this.stripe,
  });

  final String code;
  final String name;
  final Color accentLight;
  final Color accentDark;
  final Color softLight;
  final Color softDark;

  /// Aksen tambahan khas bank, dipakai sebagai garis tipis pada wordmark.
  final Color? stripe;

  static const List<BankBrand> values = [
    BankBrand(
      code: 'bca',
      name: 'BCA',
      accentLight: Color(0xFF005E9E),
      accentDark: Color(0xFF8CC4EE),
      softLight: Color(0xFFEAF3FB),
      softDark: Color(0xFF17293A),
    ),
    BankBrand(
      code: 'bni',
      name: 'BNI',
      accentLight: Color(0xFFB7410E),
      accentDark: Color(0xFFF3A276),
      softLight: Color(0xFFFDF1E9),
      softDark: Color(0xFF35231B),
    ),
    BankBrand(
      code: 'bri',
      name: 'BRI',
      accentLight: Color(0xFF1D4FA1),
      accentDark: Color(0xFF9DBEF2),
      softLight: Color(0xFFEDF2FC),
      softDark: Color(0xFF1B2436),
    ),
    BankBrand(
      code: 'mandiri',
      name: 'Mandiri',
      accentLight: Color(0xFF123A6B),
      accentDark: Color(0xFF9EC0E6),
      softLight: Color(0xFFEEF3F9),
      softDark: Color(0xFF1A2431),
      stripe: Color(0xFFF0B429),
    ),
    BankBrand(
      code: 'permata',
      name: 'Permata',
      accentLight: Color(0xFF007A3D),
      accentDark: Color(0xFF79D5A0),
      softLight: Color(0xFFE9F7EF),
      softDark: Color(0xFF162B20),
    ),
    BankBrand(
      code: 'qris',
      name: 'QRIS',
      accentLight: Color(0xFF176B45),
      accentDark: Color(0xFF7BE0A8),
      softLight: Color(0xFFEAF1DF),
      softDark: Color(0xFF162D21),
    ),
    BankBrand(
      code: 'gopay',
      name: 'GoPay',
      accentLight: Color(0xFF00880F),
      accentDark: Color(0xFF7BE085),
      softLight: Color(0xFFEAF7EC),
      softDark: Color(0xFF162E19),
    ),
    BankBrand(
      code: 'shopeepay',
      name: 'ShopeePay',
      accentLight: Color(0xFFEE4D2D),
      accentDark: Color(0xFFFF9B87),
      softLight: Color(0xFFFDEEEB),
      softDark: Color(0xFF361F1B),
    ),
  ];

  static BankBrand? of(String code) {
    final normalized = code.trim().toLowerCase();
    for (final brand in values) {
      if (brand.code == normalized) return brand;
    }
    return null;
  }

  Color accent(Brightness brightness) =>
      brightness == Brightness.dark ? accentDark : accentLight;

  Color soft(Brightness brightness) =>
      brightness == Brightness.dark ? softDark : softLight;
}

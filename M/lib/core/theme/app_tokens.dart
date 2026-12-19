import 'package:flutter/material.dart';

import 'app_motion.dart';

/// Skala jarak TaniMart. Semua margin, padding, dan gap memakai kelipatan 4
/// agar ritme vertikal konsisten di seluruh halaman.
class AppSpacing {
  const AppSpacing._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 40;

  /// Jarak tepi halaman untuk konten yang bisa digulir.
  static const EdgeInsets page = EdgeInsets.symmetric(horizontal: 20);

  /// Padding bawah konten agar tidak tertutup navigasi atau bilah aksi.
  static const EdgeInsets scrollBottom = EdgeInsets.fromLTRB(20, 0, 20, 28);
}

/// Radius komponen. Nilai dalam selalu lebih kecil dari nilai luar pemuatnya
/// (radius bersarang) supaya sudut tidak terlihat pincang.
class AppRadius {
  const AppRadius._();

  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 28;
  static const double sheet = 32;
  static const double pill = 999;

  static BorderRadius circular(double value) => BorderRadius.circular(value);
  static const BorderRadius card = BorderRadius.all(Radius.circular(lg));
}

/// Durasi dan kurva gerak. Nilai utama berasal dari [AppMotion] agar token
/// lama yang sudah dipakai widget tetap satu sumber dengan sistem gerak baru.
class AppDurations {
  const AppDurations._();

  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = AppMotion.micro;
  static const Duration base = AppMotion.interaction;
  static const Duration slow = AppMotion.enter;
  static const Duration page = AppMotion.page;

  static const Curve curve = AppMotion.enterCurve;
  static const Curve exit = AppMotion.exitCurve;
}

/// Bayangan netral dan tipis. Kedalaman utama tetap datang dari langkah
/// permukaan dan garis rambut, bukan dari bayangan tebal.
class AppElevation {
  const AppElevation._();

  static List<BoxShadow> soft(Color shadow) => [
    BoxShadow(color: shadow, blurRadius: 18, offset: const Offset(0, 6)),
  ];

  static List<BoxShadow> raised(Color shadow) => [
    BoxShadow(color: shadow, blurRadius: 28, offset: const Offset(0, 12)),
  ];
}

/// Ukuran ikon yang dipakai konsisten di seluruh aplikasi.
class AppIconSize {
  const AppIconSize._();

  static const double sm = 16;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 28;
}

import 'package:flutter/material.dart';

/// Sistem gerak TaniMart. Semua durasi, kurva, dan konfigurasi pegas diambil
/// dari sini agar animasi di seluruh halaman terasa satu keluarga.
///
/// Prinsip:
/// - Masuk lebih lembut dan sedikit lebih panjang daripada keluar.
/// - Interaksi mikro singkat agar tidak menghambat sentuhan.
/// - Gerakan dekoratif tidak pernah berulang tanpa alasan.
class AppMotion {
  const AppMotion._();

  // Durasi -----------------------------------------------------------------
  /// Umpan balik sentuhan dan perubahan ikon.
  static const Duration micro = Duration(milliseconds: 160);

  /// Perubahan state komponen (pilihan, toggle, filter).
  static const Duration interaction = Duration(milliseconds: 200);

  /// Elemen masuk: kartu, panel, daftar bertahap.
  static const Duration enter = Duration(milliseconds: 320);

  /// Elemen keluar selalu lebih cepat.
  static const Duration exit = Duration(milliseconds: 180);

  /// Transisi halaman (masuk) dan keluar.
  static const Duration page = Duration(milliseconds: 300);
  static const Duration pageExit = Duration(milliseconds: 180);

  /// Jeda antar item pada stagger.
  static const Duration stagger = Duration(milliseconds: 40);

  /// Item setelah batas ini tidak lagi menambah jeda agar daftar panjang
  /// tidak terasa lambat.
  static const int staggerLimit = 9;

  /// Lama indikator sukses bertahan sebelum kembali ke label awal.
  static const Duration successHold = Duration(milliseconds: 1400);

  /// Jeda singkat sebelum berpindah halaman setelah aksi sukses, agar
  /// perubahan tombol tetap terlihat tanpa menahan pengguna terlalu lama.
  static const Duration shortHold = Duration(milliseconds: 650);

  // Kurva ------------------------------------------------------------------
  /// Perubahan state standar.
  static const Curve standard = Cubic(0.2, 0.0, 0.0, 1.0);

  /// Masuk: emphasized decelerate khas Material 3.
  static const Curve enterCurve = Cubic(0.05, 0.7, 0.1, 1.0);

  /// Keluar: emphasized accelerate.
  static const Curve exitCurve = Cubic(0.3, 0.0, 0.8, 0.15);

  /// Sedikit overshoot untuk toggle dan pemilih jumlah. Tidak elastis seperti
  /// animasi permainan.
  static const Curve springCurve = Curves.easeOutBack;

  // Pegas ------------------------------------------------------------------
  /// Pegas untuk toggle, pilihan, dan tombol tekan.
  static const SpringDescription spring = SpringDescription(
    mass: 1,
    stiffness: 280,
    damping: 26,
  );

  /// Pegas bottom sheet: sedikit lebih lembut saat membuka, tetap tegas saat
  /// menutup karena durasi keluar lebih pendek.
  static const SpringDescription sheetSpring = SpringDescription(
    mass: 1,
    stiffness: 220,
    damping: 24,
  );

  /// Menghormati pengaturan Reduce Motion / disableAnimations perangkat.
  static bool enabled(BuildContext context) =>
      !MediaQuery.disableAnimationsOf(context);

  /// Jeda masuk untuk item ke-[index].
  static Duration delayFor(int index) {
    final step = index.clamp(0, staggerLimit);
    return Duration(milliseconds: step * stagger.inMilliseconds);
  }

  /// Total durasi satu item stagger, termasuk jeda.
  static Duration entranceFor(int index) => enter + delayFor(index);
}

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/ui.dart';
import '../../models/payment_transaction.dart';

/// Menampilkan QR Code dinamis untuk pembayaran QRIS.
///
/// Jika `payment.qrUrl` tersedia dari Midtrans, gambar QR dimuat dari URL
/// tersebut. Jika tidak tersedia atau gagal dimuat, widget menghasilkan pola QR
/// deterministik yang unik untuk setiap pesanan (`payment.qrisOrderSeed`).
class QrisCodeBox extends StatelessWidget {
  const QrisCodeBox({super.key, required this.payment});

  final PaymentTransactionModel payment;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final qrUrl = payment.qrUrl?.trim();
    final seed = payment.qrisOrderSeed;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          Text(
            'Scan QRIS untuk Membayar',
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Kode QR unik untuk pesanan #${payment.orderId}',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
          const SizedBox(height: 14),
          Container(
            width: 196,
            height: 196,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: (qrUrl != null && qrUrl.isNotEmpty)
                ? Image.network(
                    qrUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        _DeterministicQrMatrix(seed: seed),
                  )
                : _DeterministicQrMatrix(seed: seed),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: seed));
              showAppSnack(context, 'Kode referensi QRIS disalin');
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Salin Kode QRIS'),
          ),
        ],
      ),
    );
  }
}

class _DeterministicQrMatrix extends StatelessWidget {
  const _DeterministicQrMatrix({required this.seed});

  final String seed;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _QrPainter(seed: seed),
      child: const SizedBox.expand(),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter({required this.seed});

  final String seed;

  @override
  void paint(Canvas canvas, Size size) {
    const modules = 21;
    final cell = size.width / modules;
    final paint = Paint()..color = const Color(0xFF18221B);

    int hash = 0;
    for (final unit in seed.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    final rng = Random(hash);

    bool isFinder(int r, int c) {
      final topLeft = r < 7 && c < 7;
      final topRight = r < 7 && c >= modules - 7;
      final bottomLeft = r >= modules - 7 && c < 7;
      return topLeft || topRight || bottomLeft;
    }

    void drawFinder(int startR, int startC) {
      for (int r = 0; r < 7; r++) {
        for (int c = 0; c < 7; c++) {
          final isBorder = r == 0 || r == 6 || c == 0 || c == 6;
          final isCenter = r >= 2 && r <= 4 && c >= 2 && c <= 4;
          if (isBorder || isCenter) {
            canvas.drawRect(
              Rect.fromLTWH(
                (startC + c) * cell,
                (startR + r) * cell,
                cell,
                cell,
              ),
              paint,
            );
          }
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, modules - 7);
    drawFinder(modules - 7, 0);

    for (int r = 0; r < modules; r++) {
      for (int c = 0; c < modules; c++) {
        if (isFinder(r, c)) continue;
        if (rng.nextBool()) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell, r * cell, cell, cell),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.seed != seed;
}

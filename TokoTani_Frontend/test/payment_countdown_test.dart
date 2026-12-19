import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tokotani/core/theme/app_theme.dart';
import 'package:tokotani/widgets/payment/payment_components.dart';

Widget _host(String expiryTime, DateTime Function() now, {Key? key}) {
  return MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(
      body: PaymentCountdown(key: key, expiryTime: expiryTime, now: now),
    ),
  );
}

void main() {
  testWidgets(
    'countdown menampilkan kedaluwarsa lalu berhenti saat waktu habis',
    (tester) async {
      final base = DateTime(2026, 1, 1, 12);
      var now = base;
      var reads = 0;
      DateTime clock() {
        reads++;
        return now;
      }

      final expiry = base.add(const Duration(seconds: 2)).toIso8601String();
      await tester.pumpWidget(_host(expiry, clock));

      expect(find.text('Sisa waktu'), findsOneWidget);
      expect(find.text('00:00:02'), findsOneWidget);
      expect(reads, 1);

      now = base.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('00:00:01'), findsOneWidget);
      expect(reads, 2);

      now = base.add(const Duration(seconds: 3));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Waktu pembayaran habis'), findsOneWidget);
      expect(find.text('Habis'), findsOneWidget);
      expect(reads, 3);

      await tester.pump(const Duration(seconds: 5));
      expect(reads, 3);
      expect(find.text('Waktu pembayaran habis'), findsOneWidget);
    },
  );

  testWidgets('countdown tetap beralih kedaluwarsa saat sisa di bawah 1 detik', (
    tester,
  ) async {
    final base = DateTime(2026, 1, 1, 12);
    var now = base;
    DateTime clock() => now;

    final expiry = base
        .add(const Duration(milliseconds: 500))
        .toIso8601String();
    await tester.pumpWidget(_host(expiry, clock));

    expect(find.text('Sisa waktu'), findsOneWidget);

    now = base.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Waktu pembayaran habis'), findsOneWidget);
    expect(find.text('Habis'), findsOneWidget);
  });

  testWidgets('countdown membatalkan timer saat halaman ditutup', (
    tester,
  ) async {
    final base = DateTime(2026, 1, 1, 12);
    var now = base;
    var reads = 0;
    DateTime clock() {
      reads++;
      return now;
    }

    final expiry = base.add(const Duration(seconds: 30)).toIso8601String();
    await tester.pumpWidget(_host(expiry, clock));
    expect(reads, 1);

    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    final readsAfterDispose = reads;
    now = base.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 5));

    expect(reads, readsAfterDispose);
    expect(tester.takeException(), isNull);
  });

  testWidgets('perubahan expiryTime berulang tidak membuat timer ganda', (
    tester,
  ) async {
    final base = DateTime(2026, 1, 1, 12);
    var now = base;
    var reads = 0;
    DateTime clock() {
      reads++;
      return now;
    }

    const key = ValueKey('countdown');
    await tester.pumpWidget(
      _host(
        base.add(const Duration(seconds: 10)).toIso8601String(),
        clock,
        key: key,
      ),
    );
    expect(reads, 1);

    for (final seconds in [20, 25, 40]) {
      await tester.pumpWidget(
        _host(
          base.add(Duration(seconds: seconds)).toIso8601String(),
          clock,
          key: key,
        ),
      );
    }
    expect(reads, 4);

    now = base.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(reads, 5);
    expect(find.text('00:00:39'), findsOneWidget);

    now = base.add(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(reads, 6);
    expect(find.text('00:00:38'), findsOneWidget);
  });
}

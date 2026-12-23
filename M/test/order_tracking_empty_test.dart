import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tokotani/core/theme/app_theme.dart';
import 'package:tokotani/pages/order_tracking_page.dart';
import 'package:tokotani/services/api_service.dart';

http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ApiService.onUnauthorized = null;
    ApiService.resetUnauthorizedGuard();
    ApiService.authTokenReader = () async => 'token-test';
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  testWidgets('halaman lacak menampilkan pesan informatif saat riwayat kosong', (
    tester,
  ) async {
    ApiService.httpClient = MockClient((request) async {
      expect(request.url.path, '/api/pesanan/5/lacak');
      return _json({
        'status': 'sukses',
        'data': {
          'tracking': {
            'order_number': '#INV-5',
            'latest_status_label': 'Dikirim',
            'courier_name': 'JNE',
            'destination': 'Malang',
            'order_date': '2026-12-23 10:00:00',
          },
          'steps': <Map<String, dynamic>>[],
        },
      });
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const OrderTrackingPage(orderId: 5),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tracking-empty-steps')), findsOneWidget);
    expect(
      find.textContaining('Belum ada riwayat perjalanan untuk pesanan ini'),
      findsOneWidget,
    );
  });

  testWidgets('halaman lacak menampilkan langkah saat riwayat tersedia', (
    tester,
  ) async {
    ApiService.httpClient = MockClient((request) async {
      return _json({
        'status': 'sukses',
        'data': {
          'tracking': {
            'order_number': '#INV-6',
            'latest_status_label': 'Dikirim',
            'courier_name': 'JNE',
            'destination': 'Malang',
            'order_date': '2026-12-23 10:00:00',
          },
          'steps': [
            {
              'key': 'created',
              'title': 'Pesanan Dibuat',
              'description': 'Pesanan berhasil dibuat.',
              'status': 'done',
            },
            {
              'key': 'shipped',
              'title': 'Diserahkan ke Kurir',
              'description': 'Pesanan telah diserahkan kepada kurir.',
              'status': 'active',
            },
          ],
        },
      });
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const OrderTrackingPage(orderId: 6),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tracking-empty-steps')), findsNothing);
    expect(find.text('Pesanan Dibuat'), findsOneWidget);
    expect(find.text('Diserahkan ke Kurir'), findsOneWidget);
  });
}

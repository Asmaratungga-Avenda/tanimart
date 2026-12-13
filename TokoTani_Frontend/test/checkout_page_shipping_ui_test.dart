import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/pages/checkout_page.dart';
import 'package:tokotani/services/api_service.dart';

import 'test_support.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

Finder _destinationField() => find.byWidgetPredicate(
  (widget) =>
      widget is TextField &&
      (widget.decoration?.hintText ?? '').startsWith('Cari kecamatan'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiService.authTokenReader = () async => 'test-token';
    ApiService.httpClient = http.Client();
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  testWidgets(
    'bagian alamat, kurir, dan layanan terpisah serta layanan mengikuti kurir',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var costCalls = 0;
      Completer<void>? costGate;

      ApiService.httpClient = MockClient((request) async {
        final path = request.url.path;
        if (request.method == 'GET' && path.endsWith('/keranjang')) {
          return _json({
            'status': 'sukses',
            'data': {
              'items': [
                {
                  'id': 1,
                  'produk_id': 7,
                  'nama': 'Tomat',
                  'harga': 10000,
                  'jumlah': 2,
                  'stok': 10,
                  'satuan_jual': 'kg',
                },
              ],
              'subtotal': 20000,
            },
          });
        }
        if (request.method == 'GET' && path.endsWith('/kurir')) {
          return _json({
            'status': 'sukses',
            'data': [
              {'id': 1, 'nama': 'Kurir Toko', 'tarif': 8000, 'aktif': 1},
              {'id': 2, 'nama': 'JNE', 'kode': 'jne', 'tarif': 0, 'aktif': 1},
              {'id': 3, 'nama': 'POS', 'kode': 'pos', 'tarif': 0, 'aktif': 1},
            ],
          });
        }
        if (request.method == 'GET' && path.endsWith('/metode-pembayaran')) {
          return _json({
            'status': 'sukses',
            'data': [
              {'id': 1, 'nama': 'COD', 'aktif': 1},
            ],
          });
        }
        if (request.method == 'GET' && path.endsWith('/shipping/status')) {
          return _json({
            'status': 'sukses',
            'data': {
              'configured': true,
              'couriers': [
                {'id': 2, 'nama': 'JNE', 'kode': 'jne', 'tarif': 0, 'aktif': 1},
              ],
            },
          });
        }
        if (request.method == 'GET' &&
            path.endsWith('/shipping/destinations')) {
          return _json({
            'status': 'sukses',
            'data': [
              {
                'id': 22,
                'label': 'COBLONG, BANDUNG',
                'city_name': 'BANDUNG',
                'district_name': 'COBLONG',
                'province_name': 'JAWA BARAT',
              },
            ],
          });
        }
        if (request.method == 'POST' && path.endsWith('/shipping/cost')) {
          costCalls++;
          final gate = costGate;
          if (gate != null) await gate.future;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final couriers = (body['couriers'] as List<dynamic>).cast<String>();
          return _json({
            'status': 'sukses',
            'data': {
              'destination_id': body['destination_id'],
              'weight_gram': 2000,
              'services': [
                if (couriers.contains('jne'))
                  {
                    'courier_code': 'jne',
                    'courier_name': 'JNE',
                    'service': 'REG',
                    'description': 'Reguler',
                    'etd': '2-3 hari',
                    'cost': 12000,
                  },
                if (couriers.contains('pos'))
                  {
                    'courier_code': 'pos',
                    'courier_name': 'POS',
                    'service': 'REG',
                    'description': 'Reguler',
                    'etd': '3-4 hari',
                    'cost': 15000,
                  },
              ],
            },
          });
        }
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      await tester.pumpWidget(testApp(const CheckoutPage()));
      await tester.pumpAndSettle();

      expect(find.text('Alamat Pengiriman'), findsOneWidget);
      expect(find.text('Pilih Kurir'), findsOneWidget);
      expect(find.text('Pilih Layanan Pengiriman'), findsNothing);
      expect(find.text('JNE · REG'), findsNothing);
      expect(costCalls, 0);

      final alamatY = tester.getTopLeft(find.text('Alamat Pengiriman')).dy;
      final kurirY = tester.getTopLeft(find.text('Pilih Kurir')).dy;
      expect(kurirY, greaterThan(alamatY));

      await tester.ensureVisible(find.text('JNE'));
      await tester.tap(find.text('JNE'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih Layanan Pengiriman'), findsOneWidget);
      expect(find.textContaining('Pilih tujuan pengiriman'), findsOneWidget);
      expect(costCalls, 0);

      await tester.ensureVisible(_destinationField());
      await tester.enterText(_destinationField(), 'Coblong');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      costGate = Completer<void>();
      await tester.ensureVisible(find.text('COBLONG, BANDUNG'));
      await tester.tap(find.text('COBLONG, BANDUNG'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(costCalls, 1);
      expect(find.text('Memuat layanan JNE...'), findsOneWidget);

      costGate.complete();
      costGate = null;
      await tester.pumpAndSettle();

      expect(find.text('JNE · REG'), findsOneWidget);
      expect(find.text('POS · REG'), findsNothing);

      await tester.ensureVisible(find.text('POS'));
      await tester.tap(find.text('POS'));
      await tester.pumpAndSettle();

      expect(costCalls, 2);
      expect(find.text('POS · REG'), findsOneWidget);
      expect(find.text('JNE · REG'), findsNothing);
    },
  );

  testWidgets('error layanan menampilkan pesan dan tombol coba lagi', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/keranjang')) {
        return _json({
          'status': 'sukses',
          'data': {
            'items': [
              {
                'id': 1,
                'produk_id': 7,
                'nama': 'Tomat',
                'harga': 10000,
                'jumlah': 2,
                'stok': 10,
                'satuan_jual': 'kg',
              },
            ],
            'subtotal': 20000,
          },
        });
      }
      if (request.method == 'GET' && path.endsWith('/kurir')) {
        return _json({
          'status': 'sukses',
          'data': [
            {'id': 2, 'nama': 'JNE', 'kode': 'jne', 'tarif': 0, 'aktif': 1},
          ],
        });
      }
      if (request.method == 'GET' && path.endsWith('/metode-pembayaran')) {
        return _json({
          'status': 'sukses',
          'data': [
            {'id': 1, 'nama': 'COD', 'aktif': 1},
          ],
        });
      }
      if (request.method == 'GET' && path.endsWith('/shipping/status')) {
        return _json({
          'status': 'sukses',
          'data': {
            'configured': true,
            'couriers': [
              {'id': 2, 'nama': 'JNE', 'kode': 'jne', 'tarif': 0, 'aktif': 1},
            ],
          },
        });
      }
      if (request.method == 'GET' && path.endsWith('/shipping/destinations')) {
        return _json({
          'status': 'sukses',
          'data': [
            {
              'id': 22,
              'label': 'COBLONG, BANDUNG',
              'city_name': 'BANDUNG',
              'district_name': 'COBLONG',
              'province_name': 'JAWA BARAT',
            },
          ],
        });
      }
      if (request.method == 'POST' && path.endsWith('/shipping/cost')) {
        return _json({
          'status': 'gagal',
          'message': 'Layanan pengiriman sedang gangguan.',
        }, 502);
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    await tester.pumpWidget(testApp(const CheckoutPage()));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('JNE'));
    await tester.tap(find.text('JNE'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(_destinationField());
    await tester.enterText(_destinationField(), 'Coblong');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('COBLONG, BANDUNG'));
    await tester.tap(find.text('COBLONG, BANDUNG'));
    await tester.pumpAndSettle();

    expect(find.text('Layanan pengiriman sedang gangguan.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('JNE · REG'), findsNothing);
  });
}

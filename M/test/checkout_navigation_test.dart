import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/pages/checkout_page.dart';
import 'package:tokotani/pages/order_detail_page.dart';
import 'package:tokotani/pages/order_history_page.dart';
import 'package:tokotani/services/api_service.dart';

import 'test_support.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _orderPayload({int id = 9}) => {
  'id': id,
  'nama_penerima': 'Siti',
  'alamat_penerima': 'Jl. Coblong No. 1, Bandung',
  'kurir_id': 2,
  'payment_method_id': 1,
  'subtotal': 20000,
  'ongkir': 12000,
  'total_harga': 32000,
  'status': 'dikirim',
  'tanggal_antar': '2026-12-02',
  'items': <dynamic>[],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Finder nameField() => find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        (widget.decoration?.labelText ?? '') == 'Nama penerima',
  );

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
    'checkout berhasil membuka detail pesanan baru, bukan riwayat pesanan',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var checkoutCalls = 0;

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
        if (request.method == 'GET' && path.endsWith('/addresses')) {
          return _json({
            'status': 'sukses',
            'data': [
              {
                'id': 3,
                'label': 'Rumah',
                'alamat': 'Jl. Coblong No. 1, Bandung',
                'latitude': -6.88,
                'longitude': 107.61,
                'village': 'Dago',
                'district': 'Coblong',
                'city': 'Bandung',
                'province': 'Jawa Barat',
                'postal_code': '40135',
                'destination_id': 22,
                'destination_label': 'COBLONG, BANDUNG',
              },
            ],
          });
        }
        if (request.method == 'POST' && path.endsWith('/shipping/cost')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          return _json({
            'status': 'sukses',
            'data': {
              'destination_id': body['destination_id'],
              'weight_gram': 2000,
              'services': [
                {
                  'courier_code': 'jne',
                  'courier_name': 'JNE',
                  'service': 'REG',
                  'description': 'Reguler',
                  'etd': '2-3 hari',
                  'cost': 12000,
                },
              ],
            },
          });
        }
        if (request.method == 'POST' && path.endsWith('/checkout')) {
          checkoutCalls++;
          return _json({'status': 'sukses', 'data': _orderPayload()}, 201);
        }
        if (request.method == 'GET' && path.endsWith('/pesanan/9/pembayaran')) {
          return _json({
            'status': 'sukses',
            'data': {'payment': null, 'history': <dynamic>[]},
          });
        }
        if (request.method == 'GET' && path.endsWith('/pesanan/9/dokumentasi')) {
          return _json({'status': 'sukses', 'data': <dynamic>[]});
        }
        if (request.method == 'GET' && path.endsWith('/pesanan/9')) {
          return _json({'status': 'sukses', 'data': _orderPayload()});
        }
        if (request.method == 'GET' && path.endsWith('/pesanan')) {
          return _json({
            'status': 'sukses',
            'data': [_orderPayload()],
          });
        }
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      await tester.pumpWidget(testApp(const CheckoutPage()));
      await tester.pumpAndSettle();

      await tester.ensureVisible(nameField());
      await tester.enterText(nameField(), 'Siti');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('JNE'));
      await tester.tap(find.text('JNE'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('JNE · REG'));
      await tester.tap(find.text('JNE · REG'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('COD'));
      await tester.tap(find.text('COD'));
      await tester.pumpAndSettle();

      expect(find.text('Buat Pesanan'), findsOneWidget);
      await tester.ensureVisible(find.text('Buat Pesanan'));
      await tester.tap(find.text('Buat Pesanan'));

      // Rantai submit berjalan melalui beberapa Future async (checkout, reload
      // keranjang, muat pesanan) sebelum tombol menahan fase sukses
      // (AppMotion.shortHold) dan memanggil onSuccess yang menavigasi.
      // Majukan jam bertahap sampai OrderDetailPage muncul. Tidak memakai
      // pumpAndSettle di akhir karena OrderDetailPage memuat data dengan
      // indikator progres yang tidak pernah "settle".
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byType(OrderDetailPage).evaluate().isNotEmpty) break;
      }

      expect(checkoutCalls, 1);
      expect(find.byType(OrderDetailPage), findsOneWidget);
      expect(find.byType(OrderHistoryPage), findsNothing);
    },
  );
}

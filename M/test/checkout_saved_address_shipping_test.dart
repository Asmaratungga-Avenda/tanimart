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

http.Response? _baseEndpoints(http.Request request) {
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
  return null;
}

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
    'alamat tersimpan dengan cache tujuan langsung memuat ongkir RajaOngkir',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var costCalls = 0;
      int? requestedDestination;

      ApiService.httpClient = MockClient((request) async {
        final base = _baseEndpoints(request);
        if (base != null) return base;
        final path = request.url.path;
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
          costCalls++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          requestedDestination = body['destination_id'] as int?;
          return _json({
            'status': 'sukses',
            'data': {
              'destination_id': requestedDestination,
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
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      await tester.pumpWidget(testApp(const CheckoutPage()));
      await tester.pumpAndSettle();

      expect(find.text('Jl. Coblong No. 1, Bandung'), findsOneWidget);
      expect(
        find.textContaining('COBLONG, BANDUNG'),
        findsWidgets,
      );

      await tester.ensureVisible(find.text('JNE'));
      await tester.tap(find.text('JNE'));
      await tester.pumpAndSettle();

      expect(costCalls, 1);
      expect(requestedDestination, 22);
      expect(find.text('JNE · REG'), findsOneWidget);
    },
  );

  testWidgets(
    'alamat tersimpan tanpa cache tujuan diresolusi otomatis ke RajaOngkir',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var resolveCalls = 0;
      var costCalls = 0;
      int? requestedDestination;

      ApiService.httpClient = MockClient((request) async {
        final base = _baseEndpoints(request);
        if (base != null) return base;
        final path = request.url.path;
        if (request.method == 'GET' && path.endsWith('/addresses')) {
          return _json({
            'status': 'sukses',
            'data': [
              {
                'id': 4,
                'label': 'Kantor',
                'alamat': 'Jl. Dago No. 10, Bandung',
                'latitude': -6.885,
                'longitude': 107.613,
                'village': 'Dago',
                'district': 'Coblong',
                'city': 'Bandung',
                'province': 'Jawa Barat',
                'postal_code': '40135',
              },
            ],
          });
        }
        if (request.method == 'POST' &&
            path.endsWith('/shipping/resolve-destination')) {
          resolveCalls++;
          return _json({
            'status': 'sukses',
            'data': {
              'matched': true,
              'destination': {
                'id': 22,
                'label': 'COBLONG, BANDUNG',
                'city_name': 'BANDUNG',
                'district_name': 'COBLONG',
                'province_name': 'JAWA BARAT',
              },
            },
          });
        }
        if (request.method == 'POST' && path.endsWith('/shipping/cost')) {
          costCalls++;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          requestedDestination = body['destination_id'] as int?;
          return _json({
            'status': 'sukses',
            'data': {
              'destination_id': requestedDestination,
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
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      await tester.pumpWidget(testApp(const CheckoutPage()));
      await tester.pumpAndSettle();

      expect(resolveCalls, 1);
      expect(find.textContaining('COBLONG, BANDUNG'), findsWidgets);

      await tester.ensureVisible(find.text('JNE'));
      await tester.tap(find.text('JNE'));
      await tester.pumpAndSettle();

      expect(costCalls, 1);
      expect(requestedDestination, 22);
      expect(find.text('JNE · REG'), findsOneWidget);
    },
  );

  testWidgets(
    'mengganti alamat tersimpan memperbarui tujuan dan menghitung ulang ongkir',
    (tester) async {
      tester.view.physicalSize = const Size(900, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final requestedDestinations = <int?>[];

      ApiService.httpClient = MockClient((request) async {
        final base = _baseEndpoints(request);
        if (base != null) return base;
        final path = request.url.path;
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
              {
                'id': 5,
                'label': 'Toko',
                'alamat': 'Jl. Ijen No. 5, Malang',
                'latitude': -7.97,
                'longitude': 112.62,
                'village': 'Gadingkasri',
                'district': 'Klojen',
                'city': 'Malang',
                'province': 'Jawa Timur',
                'postal_code': '65115',
                'destination_id': 55,
                'destination_label': 'KLOJEN, MALANG',
              },
            ],
          });
        }
        if (request.method == 'POST' && path.endsWith('/shipping/cost')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final dest = body['destination_id'] as int?;
          requestedDestinations.add(dest);
          final cost = dest == 55 ? 18000 : 12000;
          return _json({
            'status': 'sukses',
            'data': {
              'destination_id': dest,
              'weight_gram': 2000,
              'services': [
                {
                  'courier_code': 'jne',
                  'courier_name': 'JNE',
                  'service': 'REG',
                  'description': 'Reguler',
                  'etd': '2-3 hari',
                  'cost': cost,
                },
              ],
            },
          });
        }
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      await tester.pumpWidget(testApp(const CheckoutPage()));
      await tester.pumpAndSettle();

      // Pilih kurir JNE untuk alamat pertama (destination_id = 22)
      await tester.ensureVisible(find.text('JNE'));
      await tester.tap(find.text('JNE'));
      await tester.pumpAndSettle();
      expect(requestedDestinations, [22]);

      // Buka daftar alamat tersimpan dan pilih "Toko" (destination_id = 55)
      await tester.ensureVisible(find.text('Pilih Alamat Tersimpan'));
      await tester.tap(find.text('Pilih Alamat Tersimpan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Toko'));
      await tester.pumpAndSettle();

      // Ongkir harus otomatis dihitung ulang menggunakan destination_id 55
      expect(requestedDestinations, [22, 55]);
      expect(find.textContaining('KLOJEN, MALANG'), findsWidgets);
    },
  );
}

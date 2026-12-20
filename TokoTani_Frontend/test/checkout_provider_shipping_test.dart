import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/models/courier.dart';
import 'package:tokotani/models/delivery_location.dart';
import 'package:tokotani/models/payment_method.dart';
import 'package:tokotani/providers/auth_provider.dart';
import 'package:tokotani/providers/cart_provider.dart';
import 'package:tokotani/providers/checkout_provider.dart';
import 'package:tokotani/providers/order_provider.dart';
import 'package:tokotani/services/api_service.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiService.authTokenReader = () async => 'test-token';
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  test(
    'checkout mengirim payload shipping dan memakai order dari server',
    () async {
      Map<String, dynamic>? checkoutBody;
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/keranjang')) {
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
                  'mudah_rusak': 0,
                },
              ],
              'subtotal': 20000,
            },
          });
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/checkout')) {
          checkoutBody = jsonDecode(request.body) as Map<String, dynamic>;
          return _json({
            'status': 'sukses',
            'data': {
              'id': 9,
              'nama_penerima': 'Siti',
              'alamat_penerima': 'Jl. Merdeka No. 1, Bandung',
              'kurir_id': 3,
              'payment_method_id': 2,
              'subtotal': 20000,
              'ongkir': 12000,
              'total_harga': 32000,
              'status': 'menunggu',
              'tanggal_antar': '2026-12-02',
              'items': [],
            },
          });
        }
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      final cart = CartProvider();
      await cart.loadCart();
      expect(cart.items, hasLength(1));

      final provider = CheckoutProvider(cart, AuthProvider(), OrderProvider());
      final order = await provider.submit(
        recipient: 'Siti',
        address: 'Jl. Merdeka No. 1, Bandung',
        location: const DeliveryLocation(
          address: 'Jl. Merdeka No. 1, Bandung',
          latitude: -6.914744,
          longitude: 107.609810,
        ),
        courier: const Courier(id: 3, nama: 'JNE', kode: 'jne', tarif: 15000),
        payment: const PaymentMethod(id: 2, nama: 'COD'),
        shipping: const {
          'destination_id': 22,
          'courier_code': 'jne',
          'service': 'REG',
        },
      );

      expect(order, isNotNull);
      expect(order?.id, 9);
      expect(order?.ongkir, 12000);
      expect(provider.serverErrors, isEmpty);
      expect(checkoutBody?['shipping'], {
        'destination_id': 22,
        'courier_code': 'jne',
        'service': 'REG',
      });
      expect(checkoutBody?['items'], [
        {'product_id': 7, 'quantity': 2},
      ]);
    },
  );

  test('clearShippingErrors hanya menghapus error pengiriman', () async {
    ApiService.httpClient = MockClient((request) async {
      if (request.method == 'GET' &&
          request.url.path.endsWith('/keranjang')) {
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
                'mudah_rusak': 0,
              },
            ],
            'subtotal': 20000,
          },
        });
      }
      if (request.method == 'POST' && request.url.path.endsWith('/checkout')) {
        return _json({
          'status': 'gagal',
          'message': 'Validasi gagal',
          'errors': {
            'shipping.service': ['Layanan pengiriman tidak tersedia.'],
            'kurir_id': ['Kurir tidak valid.'],
            'nama_penerima': ['Nama penerima wajib diisi.'],
          },
        }, 422);
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final cart = CartProvider();
    await cart.loadCart();
    expect(cart.selectedCount, 1);

    final provider = CheckoutProvider(
      cart,
      AuthProvider(),
      OrderProvider(),
    );
    await provider.submit(
      recipient: 'Siti',
      address: 'Jl. Merdeka No. 1, Bandung',
      location: const DeliveryLocation(
        address: 'Jl. Merdeka No. 1, Bandung',
        latitude: -6.914744,
        longitude: 107.609810,
      ),
      courier: const Courier(id: 3, nama: 'JNE', kode: 'jne', tarif: 15000),
      payment: const PaymentMethod(id: 2, nama: 'COD'),
      shipping: const {
        'destination_id': 22,
        'courier_code': 'jne',
        'service': 'REG',
      },
    );

    expect(provider.serverErrors.keys, contains('shipping.service'));
    expect(provider.serverErrors.keys, contains('kurir_id'));
    expect(provider.serverErrors.keys, contains('nama_penerima'));

    provider.clearShippingErrors();

    expect(provider.serverErrors.containsKey('shipping.service'), isFalse);
    expect(provider.serverErrors['kurir_id'], isNotNull);
    expect(provider.serverErrors['nama_penerima'], isNotNull);
  });
}

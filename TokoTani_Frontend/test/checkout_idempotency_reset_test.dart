import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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

Map<String, dynamic> _cartItem({
  required int id,
  required int produkId,
  required String nama,
  required int jumlah,
}) => {
  'id': id,
  'produk_id': produkId,
  'nama': nama,
  'harga': 10000,
  'jumlah': jumlah,
  'stok': 10,
  'satuan_jual': 'kg',
  'mudah_rusak': 0,
};

Map<String, dynamic> _orderPayload({int id = 9}) => {
  'id': id,
  'nama_penerima': 'Siti',
  'alamat_penerima': 'Jl. Merdeka No. 1, Bandung',
  'kurir_id': 3,
  'payment_method_id': 2,
  'subtotal': 20000,
  'ongkir': 10000,
  'total_harga': 30000,
  'status': 'menunggu_pembayaran',
  'tanggal_antar': '2026-12-02',
  'items': [],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ApiService.resetUnauthorizedGuard();
    ApiService.onUnauthorized = null;
    ApiService.authTokenReader = () async => 'test-token';
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
    ApiService.onUnauthorized = null;
    ApiService.resetUnauthorizedGuard();
  });

  test('submit ganda yang bersamaan hanya mengirim satu request checkout', () async {
    final checkoutCompleter = Completer<http.Response>();
    var checkoutRequests = 0;
    String? idempotencyKey;

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/keranjang')) {
        return _json({
          'status': 'sukses',
          'data': {
            'items': [
              _cartItem(id: 1, produkId: 7, nama: 'Tomat', jumlah: 2),
            ],
            'subtotal': 20000,
          },
        });
      }
      if (request.method == 'POST' && path.endsWith('/checkout')) {
        checkoutRequests++;
        idempotencyKey = request.headers['X-Kunci-Idempoten'];
        return checkoutCompleter.future;
      }
      if (request.method == 'GET' && path.endsWith('/pesanan')) {
        return _json({
          'status': 'sukses',
          'data': [_orderPayload()],
        });
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final cart = CartProvider();
    await cart.loadCart();
    final orders = OrderProvider();
    final auth = AuthProvider();
    final provider = CheckoutProvider(cart, auth, orders);

    final first = provider.submit(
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
    final second = provider.submit(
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

    expect(await second, isNull);
    await Future<void>.delayed(Duration.zero);
    expect(checkoutRequests, 1);
    expect(idempotencyKey, isNotNull);
    expect(idempotencyKey!, isNotEmpty);

    checkoutCompleter.complete(
      _json({'status': 'sukses', 'data': _orderPayload()}, 201),
    );
    final order = await first;
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(order?.id, 9);
    expect(checkoutRequests, 1);
    expect(orders.orders.map((o) => o.id), contains(9));

    provider.dispose();
    orders.dispose();
    cart.dispose();
    auth.dispose();
  });

  test('checkout hanya mengirim item terpilih dan mempertahankan produk lain di keranjang', () async {
    var checkedOut = false;
    Map<String, dynamic>? checkoutBody;

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/keranjang')) {
        if (!checkedOut) {
          return _json({
            'status': 'sukses',
            'data': {
              'items': [
                _cartItem(id: 1, produkId: 7, nama: 'Tomat', jumlah: 2),
                _cartItem(id: 2, produkId: 8, nama: 'Wortel', jumlah: 1),
              ],
              'subtotal': 30000,
            },
          });
        }
        return _json({
          'status': 'sukses',
          'data': {
            'items': [
              _cartItem(id: 2, produkId: 8, nama: 'Wortel', jumlah: 1),
            ],
            'subtotal': 10000,
          },
        });
      }
      if (request.method == 'POST' && path.endsWith('/checkout')) {
        checkedOut = true;
        checkoutBody = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({
          'status': 'sukses',
          'data': _orderPayload(),
        }, 201);
      }
      if (request.method == 'GET' && path.endsWith('/pesanan')) {
        return _json({
          'status': 'sukses',
          'data': [_orderPayload()],
        });
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final cart = CartProvider();
    await cart.loadCart();
    expect(cart.selectedCount, 2);
    cart.toggleSelection(2);
    expect(cart.selectedItems.map((item) => item.produkId), [7]);

    final orders = OrderProvider();
    final auth = AuthProvider();
    final provider = CheckoutProvider(cart, auth, orders);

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
    expect(checkoutBody?['items'], [
      {'product_id': 7, 'quantity': 2},
    ]);
    expect(cart.items.map((item) => item.produkId), [8]);
    expect(cart.subtotal, 10000);
    expect(provider.courier, isNull);
    expect(provider.payment, isNull);
    expect(provider.deliveryLocation, isNull);
    expect(provider.draftStatus, CheckoutDraftStatus.none);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    provider.dispose();
    orders.dispose();
    cart.dispose();
    auth.dispose();
  });
}

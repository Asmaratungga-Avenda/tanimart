import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/models/payment_transaction.dart';
import 'package:tokotani/providers/auth_provider.dart';
import 'package:tokotani/providers/cart_provider.dart';
import 'package:tokotani/providers/order_provider.dart';
import 'package:tokotani/providers/payment_provider.dart';
import 'package:tokotani/services/api_service.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _paymentJson({
  required int id,
  required String status,
  int orderId = 5,
}) => {
  'id': id,
  'order_id': orderId,
  'provider': 'midtrans',
  'midtrans_order_id': 'TM-$orderId-$id',
  'bank': 'bca',
  'bank_name': 'BCA',
  'payment_type': 'bank_transfer',
  'payment_type_label': 'Virtual Account',
  'status': status,
  'status_label': status == 'settlement'
      ? 'Pembayaran Berhasil'
      : 'Menunggu Pembayaran',
  'gross_amount': 25000,
  'va_number': '1234567890',
  'instructions': const ['Bayar sesuai nominal.'],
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

  test('401 paralel hanya memicu satu penanganan sesi kedaluwarsa', () async {
    ApiService.httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/auth/me')) {
        return _json({
          'status': 'sukses',
          'code': '200',
          'data': {
            'user': {
              'id': 1,
              'name': 'Ayu',
              'email': 'ayu@example.com',
            },
          },
        });
      }
      return _json({
        'status': 'gagal',
        'code': '401',
        'message': 'Unauthenticated.',
      }, 401);
    });

    final auth = AuthProvider();
    await auth.initialize();
    expect(auth.isAuthenticated, isTrue);

    var notifications = 0;
    auth.addListener(() => notifications++);

    final results = await Future.wait<Object?>([
      ApiService.getCart().then<Object?>((value) => value).catchError((e) => e),
      ApiService.getOrders().then<Object?>((value) => value).catchError((e) => e),
      ApiService.getOrder(5).then<Object?>((value) => value).catchError((e) => e),
    ]);
    await Future<void>.delayed(Duration.zero);

    expect(
      results.every((result) => result is ApiException && result.statusCode == 401),
      isTrue,
    );
    expect(auth.isAuthenticated, isFalse);
    expect(auth.user, isNull);
    expect(auth.errorMessage, contains('Sesi Anda berakhir'));
    expect(notifications, 1);
    auth.dispose();
  });

  test('gagal login dengan 401 tidak memicu handler sesi kedaluwarsa', () async {
    ApiService.httpClient = MockClient((request) async {
      return _json({
        'status': 'gagal',
        'code': '401',
        'message': 'Email atau kata sandi tidak valid.',
      }, 401);
    });

    final auth = AuthProvider();
    final ok = await auth.signIn('salah@example.com', 'salah123');
    expect(ok, isFalse);
    expect(auth.errorMessage, 'Email atau kata sandi tidak valid.');
    expect(auth.sessionError, isNull);
    expect(auth.isAuthenticated, isFalse);
    auth.dispose();
  });

  test('ganti akun mereset state keranjang, pesanan, dan pembayaran', () async {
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
                'mudah_rusak': 0,
              },
            ],
            'subtotal': 20000,
          },
        });
      }
      if (request.method == 'GET' && path.endsWith('/pesanan')) {
        return _json({
          'status': 'sukses',
          'data': [
            {
              'id': 11,
              'nama_penerima': 'Ayu',
              'alamat_penerima': 'Jl. Merdeka No. 1',
              'subtotal': 20000,
              'ongkir': 5000,
              'total_harga': 25000,
              'status': 'menunggu_pembayaran',
              'items': [],
            },
          ],
        });
      }
      if (request.method == 'GET' && path.endsWith('/pembayaran/banks')) {
        return _json({
          'status': 'sukses',
          'data': {
            'configured': true,
            'banks': [
              {
                'code': 'bca',
                'name': 'BCA',
                'type': 'Virtual Account',
                'payment_type': 'bank_transfer',
                'aktif': true,
              },
            ],
          },
        });
      }
      if (request.method == 'POST' &&
          path.endsWith('/pesanan/5/pembayaran/midtrans')) {
        return _json({
          'status': 'sukses',
          'data': {'payment': _paymentJson(id: 3, status: 'pending')},
        }, 201);
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final cart = CartProvider()..bindUser(1);
    await cart.loadCart();
    final orders = OrderProvider()..bindUser(1);
    await orders.loadOrders();
    final payment = PaymentProvider()..bindUser(1);
    await payment.loadBanks();
    await payment.startPayment(5, 'bca');

    expect(cart.items, isNotEmpty);
    expect(orders.orders, isNotEmpty);
    expect(payment.banks, isNotEmpty);
    expect(payment.payment?.id, 3);

    cart.bindUser(2);
    orders.bindUser(2);
    payment.bindUser(2);

    expect(cart.items, isEmpty);
    expect(cart.subtotal, 0);
    expect(orders.orders, isEmpty);
    expect(orders.hasLoaded, isFalse);
    expect(payment.banks, isEmpty);
    expect(payment.isConfigured, isFalse);
    expect(payment.payment, isNull);
    expect(payment.history, isEmpty);

    cart.dispose();
    orders.dispose();
    payment.dispose();
  });

  test('respons pembayaran akun lama tidak menimpa state setelah ganti akun', () async {
    final completer = Completer<http.Response>();
    ApiService.httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/pembayaran/banks')) {
        return completer.future;
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final payment = PaymentProvider()..bindUser(1);
    final loading = payment.loadBanks();
    payment.bindUser(2);

    completer.complete(
      _json({
        'status': 'sukses',
        'data': {
          'configured': true,
          'banks': [
            {
              'code': 'bca',
              'name': 'BCA',
              'type': 'Virtual Account',
              'payment_type': 'bank_transfer',
              'aktif': true,
            },
          ],
        },
      }),
    );
    await loading;

    expect(payment.banks, isEmpty);
    expect(payment.isConfigured, isFalse);
    expect(payment.isLoadingBanks, isFalse);
    payment.dispose();
  });

  test('loadPayment menggabungkan request ganda, refresh memperbarui status, clearForOrder mereset', () async {
    var paymentFetches = 0;
    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' &&
          path.endsWith('/pesanan/7/pembayaran')) {
        paymentFetches++;
        return _json({
          'status': 'sukses',
          'data': {
            'payment': _paymentJson(id: 1, status: 'pending', orderId: 7),
            'history': [_paymentJson(id: 1, status: 'pending', orderId: 7)],
          },
        });
      }
      if (request.method == 'POST' &&
          path.endsWith('/pesanan/7/pembayaran/refresh')) {
        return _json({
          'status': 'sukses',
          'data': {
            'payment': _paymentJson(id: 1, status: 'settlement', orderId: 7),
            'history': [_paymentJson(id: 1, status: 'settlement', orderId: 7)],
          },
        });
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final payment = PaymentProvider()..bindUser(1);
    await Future.wait([payment.loadPayment(7), payment.loadPayment(7)]);
    expect(paymentFetches, 1);
    expect(payment.payment?.status, 'pending');

    final refreshed = await payment.refreshPayment(7);
    expect(refreshed, isA<PaymentTransactionModel>());
    expect(payment.payment?.status, 'settlement');
    expect(payment.history.single.status, 'settlement');

    payment.clearForOrder(8);
    expect(payment.payment, isNull);
    expect(payment.history, isEmpty);
    payment.dispose();
  });
}

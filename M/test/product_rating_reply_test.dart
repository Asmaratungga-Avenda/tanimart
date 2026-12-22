import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/models/courier.dart';
import 'package:tokotani/models/order.dart';
import 'package:tokotani/models/payment_method.dart';
import 'package:tokotani/models/product_rating.dart';
import 'package:tokotani/pages/order_detail_page.dart';
import 'package:tokotani/services/api_service.dart';

import 'test_support.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

OrderModel _completedOrder() => const OrderModel(
  id: 55,
  namaPenerima: 'Pelanggan Uji',
  alamatPenerima: 'Jl. Melati No. 5',
  kurirId: 1,
  paymentMethodId: 1,
  subtotal: 24000,
  ongkir: 5000,
  totalHarga: 29000,
  status: 'selesai',
  tanggalAntar: '2026-12-20',
  courier: Courier(id: 1, nama: 'Kurir Toko', tarif: 5000, aktif: true),
  paymentMethod: PaymentMethod(
    id: 1,
    nama: 'COD',
    deskripsi: 'Bayar di tempat',
    aktif: true,
  ),
  items: [
    OrderItemModel(
      id: 1,
      orderId: 55,
      productId: 7,
      namaProduk: 'Tomat Segar',
      quantity: 2,
      hargaSatuan: 12000,
      subtotal: 24000,
    ),
  ],
);

Map<String, dynamic> _ratingJson({String? balasan}) => {
  'id': 3,
  'product_id': 7,
  'user_id': 5,
  'nama': 'Pelanggan Uji',
  'rating': 5,
  'ulasan': 'Tomatnya segar.',
  'balasan_admin': balasan,
  'dibalas_at': balasan == null ? null : '2026-12-22T09:00:00+07:00',
  'created_at': '2026-12-21T08:00:00+07:00',
  'updated_at': '2026-12-21T08:00:00+07:00',
};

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

  test('ProductRating membaca balasan admin dari API', () {
    final rating = ProductRating.fromJson(_ratingJson(balasan: 'Terima kasih!'));
    expect(rating.balasanAdmin, 'Terima kasih!');
    expect(rating.dibalasAt, '2026-12-22T09:00:00+07:00');

    final withoutReply = ProductRating.fromJson(
      _ratingJson(balasan: '   '),
    );
    expect(withoutReply.balasanAdmin, isNull);
    expect(withoutReply.dibalasAt, isNotNull);
  });

  testWidgets('Detail pesanan menampilkan balasan admin pada ulasan pelanggan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final order = _completedOrder();
    final rating = _ratingJson(balasan: 'Terima kasih sudah berbelanja!');

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/pesanan/55')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': {
            'id': 55,
            'nama_penerima': order.namaPenerima,
            'alamat_penerima': order.alamatPenerima,
            'kurir_id': 1,
            'payment_method_id': 1,
            'subtotal': 24000,
            'ongkir': 5000,
            'total_harga': 29000,
            'status': 'selesai',
            'tanggal_antar': '2026-12-20',
            'courier': {
              'id': 1,
              'nama': 'Kurir Toko',
              'tarif': 5000,
              'aktif': true,
            },
            'payment_method': {
              'id': 1,
              'nama': 'COD',
              'deskripsi': 'Bayar di tempat',
              'aktif': true,
            },
            'items': [
              {
                'id': 1,
                'order_id': 55,
                'product_id': 7,
                'nama': 'Tomat Segar',
                'quantity': 2,
                'harga_satuan': 12000,
                'subtotal': 24000,
              },
            ],
          },
        });
      }
      if (request.method == 'GET' && path.endsWith('/produk/7/rating')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': {
            'rating_rata_rata': 5.0,
            'jumlah_rating': 1,
            'rating_saya': rating,
            'ulasan': [rating],
          },
        });
      }
      return _json({'status': 'sukses', 'code': 200, 'data': []});
    });

    await tester.pumpWidget(
      testApp(OrderDetailPage(orderId: 55, initialOrder: order)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey<String>('admin-reply-7')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Balasan TaniMart'), findsOneWidget);
    expect(find.text('Terima kasih sudah berbelanja!'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Detail pesanan tidak menampilkan blok balasan bila belum dibalas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final order = _completedOrder();
    final rating = _ratingJson();

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/pesanan/55')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': {
            'id': 55,
            'nama_penerima': order.namaPenerima,
            'alamat_penerima': order.alamatPenerima,
            'kurir_id': 1,
            'payment_method_id': 1,
            'subtotal': 24000,
            'ongkir': 5000,
            'total_harga': 29000,
            'status': 'selesai',
            'tanggal_antar': '2026-12-20',
            'courier': {
              'id': 1,
              'nama': 'Kurir Toko',
              'tarif': 5000,
              'aktif': true,
            },
            'payment_method': {
              'id': 1,
              'nama': 'COD',
              'deskripsi': 'Bayar di tempat',
              'aktif': true,
            },
            'items': [
              {
                'id': 1,
                'order_id': 55,
                'product_id': 7,
                'nama': 'Tomat Segar',
                'quantity': 2,
                'harga_satuan': 12000,
                'subtotal': 24000,
              },
            ],
          },
        });
      }
      if (request.method == 'GET' && path.endsWith('/produk/7/rating')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': {
            'rating_rata_rata': 5.0,
            'jumlah_rating': 1,
            'rating_saya': rating,
            'ulasan': [rating],
          },
        });
      }
      return _json({'status': 'sukses', 'code': 200, 'data': []});
    });

    await tester.pumpWidget(
      testApp(OrderDetailPage(orderId: 55, initialOrder: order)),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Ubah Rating'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('Balasan TaniMart'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('admin-reply-7')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}

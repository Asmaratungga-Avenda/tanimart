import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/models/courier.dart';
import 'package:tokotani/models/order.dart';
import 'package:tokotani/models/payment_method.dart';
import 'package:tokotani/models/product.dart';
import 'package:tokotani/models/product_rating.dart';
import 'package:tokotani/pages/order_detail_page.dart';
import 'package:tokotani/pages/product_detail_page.dart';
import 'package:tokotani/services/api_service.dart';

import 'test_support.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _productJson() => {
  'id': 7,
  'nama': 'Tomat Segar',
  'harga': 12000,
  'harga_akhir': 12000,
  'is_promo': false,
  'is_kenaikan_harga': false,
  'kategori': 'Sayuran',
  'stok': 10,
  'tersedia': true,
  'deskripsi': 'Tomat segar dari kebun lokal.',
  'satuan_jual': 'kg',
  'mudah_rusak': false,
  'rating_rata_rata': 4.5,
  'jumlah_rating': 2,
};

OrderModel _sampleOrder({String status = 'menunggu_pembayaran'}) => OrderModel(
  id: 55,
  namaPenerima: 'Pelanggan Uji',
  alamatPenerima: 'Jl. Melati No. 5',
  kurirId: 1,
  paymentMethodId: 1,
  subtotal: 24000,
  ongkir: 5000,
  totalHarga: 29000,
  status: status,
  tanggalAntar: '2026-12-20',
  courier: const Courier(id: 1, nama: 'Kurir Toko', tarif: 5000, aktif: true),
  paymentMethod: const PaymentMethod(
    id: 1,
    nama: 'COD',
    deskripsi: 'Bayar di tempat',
    aktif: true,
  ),
  items: const [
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ApiService.authTokenReader = () async => null;
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  test('Product dan ringkasan rating membaca field rating dari API', () {
    final product = Product.fromJson(_productJson());
    expect(product.ratingRataRata, 4.5);
    expect(product.jumlahRating, 2);

    final summary = ProductRatingSummary.fromJson({
      'rating_rata_rata': '4.3',
      'jumlah_rating': '3',
      'rating_saya': {
        'id': 9,
        'product_id': 7,
        'user_id': 5,
        'nama': 'Sari',
        'rating': 5,
        'ulasan': 'Segar!',
      },
      'ulasan': [
        {
          'id': 9,
          'product_id': 7,
          'user_id': 5,
          'nama': 'Sari',
          'rating': 5,
          'ulasan': 'Segar!',
        },
        {'id': 8, 'product_id': 7, 'nama': 'Budi', 'rating': 4},
      ],
    });

    expect(summary.rataRata, 4.3);
    expect(summary.jumlah, 3);
    expect(summary.ratingSaya?.rating, 5);
    expect(summary.ratingSaya?.nama, 'Sari');
    expect(summary.ulasan, hasLength(2));
    expect(summary.ulasan.last.ulasan, isNull);
    expect(summary.ulasan.last.nama, 'Budi');
  });

  testWidgets('Detail produk tidak menampilkan rating sebelum checkout', (
    tester,
  ) async {
    var ratingRequests = 0;
    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (path.contains('/rating')) {
        ratingRequests++;
      }
      if (request.method == 'GET' && path.endsWith('/produk/7')) {
        return _json({'status': 'sukses', 'code': 200, 'data': _productJson()});
      }
      if (request.method == 'GET' && path.endsWith('/keranjang')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': {'items': [], 'subtotal': 0},
        });
      }
      return _json({'status': 'sukses', 'code': 200, 'data': []});
    });

    await tester.pumpWidget(testApp(const ProductDetailPage(productId: 7)));
    await tester.pumpAndSettle();

    expect(find.text('Rating & Ulasan Pelanggan'), findsNothing);
    expect(find.text('Beri Rating'), findsNothing);
    expect(find.text('Ubah Rating'), findsNothing);
    expect(ratingRequests, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Pelanggan dapat memberi dan mengubah rating setelah pesanan selesai dikirim',
    (tester) async {
      int? myRating;
      String? myUlasan;
      final submitted = <Map<String, dynamic>>[];

      Map<String, dynamic> currentSummary() {
        final mine = myRating == null
            ? null
            : {
                'id': 3,
                'product_id': 7,
                'user_id': 5,
                'nama': 'Pelanggan Uji',
                'rating': myRating,
                'ulasan': myUlasan,
                'created_at': '2026-12-19T08:00:00Z',
                'updated_at': '2026-12-19T08:00:00Z',
              };
        return {
          'rating_rata_rata': myRating?.toDouble() ?? 0.0,
          'jumlah_rating': myRating == null ? 0 : 1,
          'rating_saya': mine,
          'ulasan': mine == null ? [] : [mine],
        };
      }

      final order = _sampleOrder(status: 'selesai');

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
            'data': currentSummary(),
          });
        }
        if (request.method == 'POST' && path.endsWith('/produk/7/rating')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          submitted.add(body);
          myRating = body['rating'] as int;
          myUlasan = body['ulasan']?.toString();
          return _json({
            'status': 'sukses',
            'code': 201,
            'data': currentSummary(),
          });
        }
        return _json({'status': 'sukses', 'code': 200, 'data': []});
      });

      await tester.pumpWidget(
        testApp(OrderDetailPage(orderId: 55, initialOrder: order)),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Beri Rating'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Beri Rating'), findsOneWidget);
      await tester.tap(find.text('Beri Rating'));
      await tester.pumpAndSettle();

      expect(find.text('Beri Rating Produk'), findsOneWidget);
      await tester.ensureVisible(find.text('Kirim Rating'));
      await tester.tap(find.text('Kirim Rating'));
      await tester.pumpAndSettle();
      expect(find.text('Pilih jumlah bintang terlebih dahulu.'), findsOneWidget);
      expect(submitted, isEmpty);

      await tester.tap(find.byKey(const ValueKey<String>('rating-star-5')));
      await tester.pump();
      expect(find.text('5 dari 5 bintang'), findsOneWidget);
      await tester.enterText(
        find.byType(TextField).last,
        '  Sangat segar!  ',
      );
      await tester.ensureVisible(find.text('Kirim Rating'));
      await tester.tap(find.text('Kirim Rating'));
      await tester.pumpAndSettle();

      expect(submitted, [
        {'rating': 5, 'ulasan': 'Sangat segar!'},
      ]);
      expect(find.text('Beri Rating Produk'), findsNothing);
      expect(
        find.text('Terima kasih! Rating Anda sudah disimpan.'),
        findsOneWidget,
      );
      expect(find.text('Ubah Rating'), findsOneWidget);
      expect(find.text('5/5'), findsOneWidget);
      expect(find.text('Sangat segar!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Pesanan belum selesai dikirim atau dibatalkan tidak menampilkan tombol Beri Rating',
    (tester) async {
      for (final status in [
        'menunggu_pembayaran',
        'menunggu_konfirmasi',
        'dibayar',
        'diproses',
        'dikirim',
        'tiba',
        'dibatalkan',
      ]) {
        var ratingRequests = 0;
        final order = _sampleOrder(status: status);
        ApiService.httpClient = MockClient((request) async {
          if (request.url.path.contains('/rating')) {
            ratingRequests++;
          }
          if (request.method == 'GET' && request.url.path.endsWith('/pesanan/55')) {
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
                'status': status,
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
          return _json({'status': 'sukses', 'code': 200, 'data': []});
        });

        await tester.pumpWidget(
          testApp(
            OrderDetailPage(
              key: ValueKey<String>('order-$status'),
              orderId: 55,
              initialOrder: order,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Beri Rating'),
          findsNothing,
          reason: 'Status $status seharusnya belum bisa diberi rating',
        );
        expect(
          find.text('Ubah Rating'),
          findsNothing,
          reason: 'Status $status seharusnya belum bisa mengubah rating',
        );
        expect(
          ratingRequests,
          0,
          reason: 'Status $status tidak perlu memuat rating',
        );
      }
    },
  );
}

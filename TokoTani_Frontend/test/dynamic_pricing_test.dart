import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/models/product.dart';
import 'package:tokotani/pages/home_page.dart';
import 'package:tokotani/providers/product_provider.dart';
import 'package:tokotani/services/api_service.dart';
import 'package:tokotani/widgets/product_card.dart';

import 'test_support.dart';

const Map<String, dynamic> _promoJson = {
  'id': 3,
  'nama': 'Tomat Promo',
  'harga': 12000,
  'harga_akhir': 7000,
  'is_promo': true,
  'is_kenaikan_harga': false,
  'kategori': 'Sayuran',
  'stok': 10,
  'tersedia': true,
  'satuan_jual': 'kg',
};

const Map<String, dynamic> _naikJson = {
  'id': 2,
  'nama': 'Cabai Naik',
  'harga': 9000,
  'harga_akhir': 9900,
  'is_promo': false,
  'is_kenaikan_harga': true,
  'kategori': 'Sayuran',
  'stok': 10,
  'tersedia': true,
  'satuan_jual': 'kg',
};

const Map<String, dynamic> _normalJson = {
  'id': 1,
  'nama': 'Bayam Normal',
  'harga': 8000,
  'harga_akhir': 8000,
  'is_promo': false,
  'is_kenaikan_harga': false,
  'kategori': 'Sayuran',
  'stok': 10,
  'tersedia': true,
  'satuan_jual': 'ikat',
};

http.Response _jsonResponse(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json'},
);

void _configureMockApi() {
  SharedPreferences.setMockInitialValues({});
  ApiService.authTokenReader = () async => null;
  ApiService.httpClient = MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/produk')) {
      return _jsonResponse({
        'status': 'sukses',
        'code': 200,
        'data': [_promoJson, _naikJson, _normalJson],
        'meta': {
          'current_page': 1,
          'last_page': 1,
          'total': 3,
          'per_page': 15,
        },
      });
    }
    if (path.endsWith('/kategori')) {
      return _jsonResponse({
        'status': 'sukses',
        'code': 200,
        'data': [
          {'id': 1, 'nama_kategori': 'Sayuran', 'gambar': null},
        ],
      });
    }
    if (path.endsWith('/banners') || path.endsWith('/banner')) {
      return _jsonResponse({'status': 'sukses', 'code': 200, 'data': []});
    }
    return _jsonResponse({'status': 'sukses', 'code': 200, 'data': []});
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(_configureMockApi);

  group('Product harga dinamis', () {
    test('membaca harga akhir, promo, dan kenaikan dari server', () {
      final promo = Product.fromJson(_promoJson);
      expect(promo.harga, 12000);
      expect(promo.hargaAkhir, 7000);
      expect(promo.isPromo, isTrue);
      expect(promo.isKenaikanHarga, isFalse);
      expect(promo.hargaTampil, 7000);

      final naik = Product.fromJson(_naikJson);
      expect(naik.isPromo, isFalse);
      expect(naik.isKenaikanHarga, isTrue);
      expect(naik.hargaTampil, 9900);

      final normal = Product.fromJson(_normalJson);
      expect(normal.isPromo, isFalse);
      expect(normal.isKenaikanHarga, isFalse);
      expect(normal.hargaTampil, 8000);
    });

    test('promo tidak dianggap aktif bila harga akhir tidak lebih murah', () {
      final product = Product.fromJson({
        ..._promoJson,
        'harga_akhir': 12000,
      });
      expect(product.isPromo, isFalse);
      expect(product.isKenaikanHarga, isFalse);
      expect(product.hargaTampil, 12000);
    });

    test('pengurutan harga memakai harga tampil setelah diskon/kenaikan', () async {
      final provider = ProductProvider();
      await provider.ensureLoaded();

      provider.setSort(ProductSort.priceAsc);
      expect(
        provider.filtered.map((p) => p.nama).toList(),
        ['Tomat Promo', 'Bayam Normal', 'Cabai Naik'],
      );

      provider.setSort(ProductSort.priceDesc);
      expect(
        provider.filtered.map((p) => p.nama).toList(),
        ['Cabai Naik', 'Bayam Normal', 'Tomat Promo'],
      );
    });
  });

  group('Tampilan harga dinamis', () {
    testWidgets('ProductCard menandai diskon dan mencoret harga normal', (
      tester,
    ) async {
      final product = Product.fromJson(_promoJson);
      await tester.pumpWidget(
        testApp(
          Scaffold(
            body: Center(
              child: SizedBox(
                width: 180,
                height: ProductCard.extentFor(180, 1),
                child: ProductCard(
                  product: product,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('HARGA PROMO'), findsOneWidget);
      expect(find.text('DISKON'), findsOneWidget);
      expect(find.text('Rp 7.000'), findsOneWidget);
      expect(find.text('Rp 12.000'), findsOneWidget);
      final oldPrice = tester.widget<Text>(find.text('Rp 12.000'));
      expect(oldPrice.style?.decoration, TextDecoration.lineThrough);
    });

    testWidgets('ProductCard menandai kenaikan harga otomatis', (
      tester,
    ) async {
      final product = Product.fromJson(_naikJson);
      await tester.pumpWidget(
        testApp(
          Scaffold(
            body: Center(
              child: SizedBox(
                width: 180,
                height: ProductCard.extentFor(180, 1),
                child: ProductCard(
                  product: product,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('HARGA NAIK 10%'), findsOneWidget);
      expect(find.text('+10%'), findsOneWidget);
      expect(find.text('Rp 9.900'), findsOneWidget);
    });

    testWidgets('Beranda menampilkan bagian promo/harga dinamis tanpa Tambah Cepat', (
      tester,
    ) async {
      await tester.pumpWidget(testApp(const HomePage()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(
        find.byTooltip('Tambah cepat ke keranjang'),
        findsNothing,
      );
      expect(find.text('Tambah cepat'), findsNothing);

      const pricingStatus =
          'Promo aktif — sebagian produk lain naik 10% karena jam sibuk/akhir pekan';
      final homeScroll = find.byType(Scrollable).first;

      await tester.scrollUntilVisible(
        find.text(pricingStatus),
        200,
        scrollable: homeScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text(pricingStatus), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Promo & Harga Dinamis'),
        200,
        scrollable: homeScroll,
      );
      await tester.pumpAndSettle();
      expect(find.text('Promo & Harga Dinamis'), findsOneWidget);

      await tester.drag(homeScroll, const Offset(0, -260));
      await tester.pumpAndSettle();
      expect(find.text('DISKON'), findsWidgets);
      expect(find.text('+10%'), findsWidgets);
      expect(find.text('Rp 7.000'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}

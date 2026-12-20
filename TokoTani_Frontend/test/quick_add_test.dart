import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/pages/home_page.dart';
import 'package:tokotani/pages/product_catalog_page.dart';
import 'package:tokotani/services/api_service.dart';
import 'package:tokotani/widgets/quick_cart_stepper.dart';

import 'test_support.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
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

  testWidgets(
    'Beranda tidak menampilkan Tambah Cepat dan menyediakan +/- langsung di produk',
    (tester) async {
    var nextId = 1;
    final cartRows = <Map<String, dynamic>>[];
    var postCalls = 0;
    var putCalls = 0;
    var deleteCalls = 0;

    Map<String, dynamic> cartResponse() {
      final items = [
        for (final row in cartRows)
          {
            'id': row['id'],
            'produk_id': 21,
            'nama': 'Wortel Segar',
            'harga': 8000,
            'jumlah': row['jumlah'],
            'stok': 5,
            'satuan_jual': 'kg',
          },
      ];
      final subtotal = cartRows.fold<int>(
        0,
        (sum, row) => sum + 8000 * (row['jumlah'] as int),
      );
      return {
        'status': 'sukses',
        'code': 200,
        'data': {'items': items, 'subtotal': subtotal},
      };
    }

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/produk')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': [
            {
              'id': 21,
              'nama': 'Wortel Segar',
              'harga': 8000,
              'harga_akhir': 8000,
              'is_promo': false,
              'is_kenaikan_harga': false,
              'kategori': 'Sayuran',
              'stok': 5,
              'tersedia': true,
              'satuan_jual': 'kg',
              'mudah_rusak': false,
            },
          ],
          'meta': {
            'current_page': 1,
            'last_page': 1,
            'total': 1,
            'per_page': 15,
          },
        });
      }
      if (path.endsWith('/kategori')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': [
            {'id': 1, 'nama_kategori': 'Sayuran', 'gambar': null},
          ],
        });
      }
      if (path.endsWith('/banners') || path.endsWith('/banner')) {
        return _json({'status': 'sukses', 'code': 200, 'data': []});
      }
      if (path.endsWith('/keranjang') && request.method == 'GET') {
        return _json(cartResponse());
      }
      if (path.endsWith('/keranjang') && request.method == 'POST') {
        postCalls++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final quantity = (body['jumlah'] as num).toInt();
        final existing = cartRows.where((row) => row['id'] == 1).firstOrNull;
        if (existing == null) {
          cartRows.add({'id': nextId++, 'jumlah': quantity});
        } else {
          existing['jumlah'] = (existing['jumlah'] as int) + quantity;
        }
        return _json({'status': 'sukses', 'code': 201, 'data': {}});
      }
      if (request.method == 'PUT' &&
          RegExp(r'/keranjang/\d+$').hasMatch(path)) {
        putCalls++;
        final id = int.parse(path.split('/').last);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final row = cartRows.firstWhere((row) => row['id'] == id);
        row['jumlah'] = (body['jumlah'] as num).toInt();
        return _json({'status': 'sukses', 'code': 200, 'data': {}});
      }
      if (request.method == 'DELETE' &&
          RegExp(r'/keranjang/\d+$').hasMatch(path)) {
        deleteCalls++;
        final id = int.parse(path.split('/').last);
        cartRows.removeWhere((row) => row['id'] == id);
        return _json({'status': 'sukses', 'code': 200, 'data': {}});
      }
      return _json({'status': 'sukses', 'code': 200, 'data': []});
    });

    final plus = find.byTooltip('Tambah jumlah Wortel Segar').first;
    final minus = find.byTooltip('Kurangi jumlah Wortel Segar').first;
    Finder quantityText(String value) => find.descendant(
      of: find.byType(QuickCartStepper).first,
      matching: find.text(value),
    );

    await tester.pumpWidget(testApp(const HomePage()));
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byTooltip('Tambah cepat ke keranjang'), findsNothing);
    expect(find.text('Tambah cepat'), findsNothing);

    await tester.scrollUntilVisible(
      find.byType(QuickCartStepper).first,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(plus, findsOneWidget);
    expect(minus, findsOneWidget);
    expect(quantityText('0'), findsOneWidget);

    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(postCalls, 1);
    expect(cartRows.single['jumlah'], 1);
    expect(quantityText('1'), findsOneWidget);

    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(putCalls, 1);
    expect(cartRows.single['jumlah'], 2);
    expect(quantityText('2'), findsOneWidget);

    await tester.tap(minus);
    await tester.pumpAndSettle();
    expect(putCalls, 2);
    expect(cartRows.single['jumlah'], 1);
    expect(quantityText('1'), findsOneWidget);

    await tester.tap(minus);
    await tester.pumpAndSettle();
    expect(deleteCalls, 1);
    expect(cartRows, isEmpty);
    expect(quantityText('0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Halaman Produk menyediakan +/- langsung di kartu produk', (
    tester,
  ) async {
    var postCalls = 0;
    final cartRows = <Map<String, dynamic>>[];

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/produk')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': [
            {
              'id': 21,
              'nama': 'Wortel Segar',
              'harga': 8000,
              'harga_akhir': 8000,
              'is_promo': false,
              'is_kenaikan_harga': false,
              'kategori': 'Sayuran',
              'stok': 5,
              'tersedia': true,
              'satuan_jual': 'kg',
              'mudah_rusak': false,
            },
          ],
          'meta': {
            'current_page': 1,
            'last_page': 1,
            'total': 1,
            'per_page': 15,
          },
        });
      }
      if (path.endsWith('/kategori')) {
        return _json({'status': 'sukses', 'code': 200, 'data': []});
      }
      if (path.endsWith('/keranjang') && request.method == 'GET') {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': {
            'items': [
              for (final row in cartRows)
                {
                  'id': row['id'],
                  'produk_id': 21,
                  'nama': 'Wortel Segar',
                  'harga': 8000,
                  'jumlah': row['jumlah'],
                  'stok': 5,
                  'satuan_jual': 'kg',
                },
            ],
            'subtotal': cartRows.fold<int>(
              0,
              (sum, row) => sum + 8000 * (row['jumlah'] as int),
            ),
          },
        });
      }
      if (path.endsWith('/keranjang') && request.method == 'POST') {
        postCalls++;
        cartRows.add({'id': 1, 'jumlah': 1});
        return _json({'status': 'sukses', 'code': 201, 'data': {}});
      }
      return _json({'status': 'sukses', 'code': 200, 'data': []});
    });

    await tester.pumpWidget(testApp(const ProductCatalogPage()));
    await tester.pumpAndSettle();

    expect(find.byType(QuickCartStepper), findsOneWidget);
    await tester.tap(find.byTooltip('Tambah jumlah Wortel Segar'));
    await tester.pumpAndSettle();
    expect(postCalls, 1);
    expect(
      find.descendant(
        of: find.byType(QuickCartStepper),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}

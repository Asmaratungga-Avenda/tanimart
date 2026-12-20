import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/pages/checkout_page.dart';
import 'package:tokotani/pages/profile_page.dart';
import 'package:tokotani/providers/address_provider.dart';
import 'package:tokotani/providers/checkout_provider.dart';
import 'package:tokotani/services/address_store.dart';
import 'package:tokotani/services/api_service.dart';

import 'test_support.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _row({
  required int id,
  String label = 'Rumah',
  String name = 'Sari Penerima',
  String address = 'Jl. Panen Raya No. 12, Sleman, Yogyakarta',
  bool isDefault = false,
}) => {
  'id': id,
  'label': label,
  'nama_penerima': name,
  'alamat': address,
  'latitude': -7.7828,
  'longitude': 110.3671,
  'accuracy': 15.5,
  'village': 'Sinduadi',
  'district': 'Mlati',
  'city': 'Sleman',
  'province': 'DI Yogyakarta',
  'postal_code': '55284',
  'is_default': isDefault,
};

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

  test('AddressStore menyimpan alamat default dan tidak menimpa yang sudah ada', () async {
    SharedPreferences.setMockInitialValues({});
    const saved = SavedAddress(
      id: 12,
      label: 'Rumah',
      name: 'Sari',
      address: 'Jl. Panen Raya No. 12, Sleman',
      latitude: -7.7828,
      longitude: 110.3671,
      accuracy: 15.5,
      village: 'Sinduadi',
      district: 'Mlati',
      city: 'Sleman',
      province: 'DI Yogyakarta',
      postalCode: '55284',
      isDefault: true,
    );

    await AddressStore.save(5, saved);
    final loaded = await AddressStore.load(5);
    expect(loaded, isNotNull);
    expect(loaded!.id, 12);
    expect(loaded.label, 'Rumah');
    expect(loaded.name, 'Sari');
    expect(loaded.address, 'Jl. Panen Raya No. 12, Sleman');
    expect(loaded.latitude, -7.7828);
    expect(loaded.longitude, 110.3671);
    expect(loaded.accuracy, 15.5);
    expect(loaded.village, 'Sinduadi');
    expect(loaded.postalCode, '55284');
    expect(loaded.isDefault, isTrue);

    await AddressStore.saveIfAbsent(
      5,
      const SavedAddress(
        name: 'Alamat Checkout Lain',
        address: 'Jl. Lain No. 99, Sleman',
        latitude: -7.7,
        longitude: 110.4,
      ),
    );
    final after = await AddressStore.load(5);
    expect(after!.name, 'Sari');
    expect(after.address, 'Jl. Panen Raya No. 12, Sleman');

    await AddressStore.clear(5);
    expect(await AddressStore.load(5), isNull);
  });

  test('AddressProvider memuat, menambah, menjadikan utama, dan menghapus alamat', () async {
    SharedPreferences.setMockInitialValues({});
    final rows = <Map<String, dynamic>>[
      _row(id: 10, label: 'Rumah', isDefault: true),
    ];
    var nextId = 11;

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/alamat')) {
        return _json({'status': 'sukses', 'code': 200, 'data': rows});
      }
      if (request.method == 'POST' && path.endsWith('/alamat')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final makeDefault = rows.isEmpty || body['is_default'] == true;
        if (makeDefault) {
          for (final row in rows) {
            row['is_default'] = false;
          }
        }
        final created = {
          ..._row(
            id: nextId++,
            label: body['label']?.toString() ?? 'Alamat',
            name: body['nama_penerima']?.toString() ?? '',
            address: body['alamat']?.toString() ?? '',
            isDefault: makeDefault,
          ),
        };
        rows.add(created);
        return _json({'status': 'sukses', 'code': 201, 'data': created}, 201);
      }
      final setDefault = RegExp(r'/alamat/(\d+)/utama$').firstMatch(path);
      if (request.method == 'POST' && setDefault != null) {
        final id = int.parse(setDefault.group(1)!);
        for (final row in rows) {
          row['is_default'] = row['id'] == id;
        }
        final row = rows.firstWhere((row) => row['id'] == id);
        return _json({'status': 'sukses', 'code': 200, 'data': row});
      }
      final delete = RegExp(r'/alamat/(\d+)$').firstMatch(path);
      if (request.method == 'DELETE' && delete != null) {
        final id = int.parse(delete.group(1)!);
        final wasDefault =
            rows.firstWhere((row) => row['id'] == id)['is_default'] == true;
        rows.removeWhere((row) => row['id'] == id);
        if (wasDefault && rows.isNotEmpty) {
          rows.first['is_default'] = true;
        }
        return _json({'status': 'sukses', 'code': 200, 'data': null});
      }
      return _json({'status': 'gagal', 'code': 404, 'message': 'Tidak ditemukan'}, 404);
    });

    final provider = AddressProvider()..bindUser(5);
    await provider.load();
    expect(provider.addresses, hasLength(1));
    expect(provider.defaultAddress?.id, 10);
    expect((await AddressStore.load(5))?.id, 10);

    final addError = await provider.addAddress(
      const SavedAddress(
        label: 'Kantor',
        name: 'Sari Kantor',
        address: 'Jl. Kantor No. 5, Sleman',
        latitude: -7.78,
        longitude: 110.36,
      ),
    );
    expect(addError, isNull);
    expect(provider.addresses, hasLength(2));
    expect(provider.defaultAddress?.id, 10);
    expect((await AddressStore.load(5))?.id, 10);

    final defaultError = await provider.setDefaultAddress(11);
    expect(defaultError, isNull);
    expect(provider.defaultAddress?.id, 11);
    expect(provider.defaultAddress?.label, 'Kantor');
    expect((await AddressStore.load(5))?.id, 11);

    final deleteError = await provider.deleteAddress(11);
    expect(deleteError, isNull);
    expect(provider.addresses, hasLength(1));
    expect(provider.defaultAddress?.id, 10);
    expect((await AddressStore.load(5))?.id, 10);
  });

  testWidgets('Akun menampilkan alamat utama dan dapat mengubahnya', (tester) async {
    final rows = <Map<String, dynamic>>[
      _row(id: 10, label: 'Rumah', isDefault: true),
    ];
    var putCalls = 0;

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/alamat')) {
        return _json({'status': 'sukses', 'code': 200, 'data': rows});
      }
      if (request.method == 'PUT' && path.endsWith('/alamat/10')) {
        putCalls++;
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        rows[0] = {
          ...rows[0],
          'label': body['label'],
          'nama_penerima': body['nama_penerima'],
          'alamat': body['alamat'],
          'is_default': true,
        };
        return _json({'status': 'sukses', 'code': 200, 'data': rows[0]});
      }
      return _json({'status': 'gagal', 'code': 404, 'message': 'Tidak ditemukan'}, 404);
    });

    await tester.pumpWidget(testApp(const ProfilePage()));
    await tester.pumpAndSettle();

    expect(find.text('Alamat Pengiriman'), findsOneWidget);
    expect(find.textContaining('Rumah ·'), findsOneWidget);

    await tester.tap(find.text('Alamat Pengiriman'));
    await tester.pumpAndSettle();

    expect(find.text('Alamat Pengiriman'), findsOneWidget);
    expect(find.text('Utama'), findsOneWidget);
    expect(find.text('Sari Penerima'), findsOneWidget);
    expect(find.text('Jl. Panen Raya No. 12, Sleman, Yogyakarta'), findsOneWidget);
    expect(find.text('Ubah'), findsOneWidget);
    expect(find.text('Hapus'), findsOneWidget);

    await tester.tap(find.text('Ubah'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah Alamat'), findsOneWidget);
    expect(find.text('Simpan Alamat'), findsOneWidget);

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(3));
    await tester.enterText(fields.at(1), 'Sari Baru');
    await tester.enterText(
      fields.at(2),
      'Jl. Baru No. 9, Sleman, Yogyakarta',
    );
    await tester.tap(find.text('Simpan Alamat'));
    await tester.pumpAndSettle();

    expect(putCalls, 1);
    expect(find.text('Ubah Alamat'), findsNothing);
    expect(find.text('Alamat Pengiriman'), findsOneWidget);
    expect(find.text('Sari Baru'), findsOneWidget);
    expect(find.text('Jl. Baru No. 9, Sleman, Yogyakarta'), findsOneWidget);
    expect(
      find.text('Alamat pengiriman berhasil diperbarui.'),
      findsOneWidget,
    );
    final cached = await AddressStore.load(null);
    expect(cached?.name, 'Sari Baru');
    expect(cached?.isDefault, isTrue);
  });

  testWidgets('Checkout otomatis memakai alamat default dari server', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var addressFetches = 0;
    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/alamat')) {
        addressFetches++;
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': [
            _row(
              id: 10,
              name: 'Sari Default',
              address: 'Jl. Panen Raya No. 12, Sleman',
              isDefault: true,
            ),
          ],
        });
      }
      if (request.method == 'GET' && path.endsWith('/keranjang')) {
        return _json({
          'status': 'sukses',
          'code': 200,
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
          'code': 200,
          'data': [
            {'id': 1, 'nama': 'Kurir Toko', 'tarif': 8000, 'aktif': 1},
          ],
        });
      }
      if (request.method == 'GET' && path.endsWith('/metode-pembayaran')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': [
            {'id': 1, 'nama': 'COD', 'aktif': 1},
          ],
        });
      }
      if (request.method == 'GET' && path.endsWith('/shipping/status')) {
        return _json({
          'status': 'sukses',
          'code': 200,
          'data': {'configured': false, 'couriers': []},
        });
      }
      return _json({'status': 'sukses', 'code': 200, 'data': []});
    });

    await tester.pumpWidget(testApp(const CheckoutPage()));
    await tester.pumpAndSettle();

    Finder fieldWithLabel(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );

    final nameField = tester.widget<TextField>(fieldWithLabel('Nama penerima'));
    final addressField = tester.widget<TextField>(
      fieldWithLabel('Alamat lengkap'),
    );
    expect(nameField.controller?.text, 'Sari Default');
    expect(addressField.controller?.text, 'Jl. Panen Raya No. 12, Sleman');
    expect(addressFetches, greaterThanOrEqualTo(1));

    final checkoutProvider = Provider.of<CheckoutProvider>(
      tester.element(find.text('Alamat Pengiriman')),
      listen: false,
    );
    expect(checkoutProvider.deliveryLocation?.latitude, -7.7828);
    expect(checkoutProvider.deliveryLocation?.longitude, 110.3671);

    final cached = await AddressStore.load(null);
    expect(cached?.id, 10);
    expect(cached?.name, 'Sari Default');
    expect(cached?.isDefault, isTrue);
  });
}

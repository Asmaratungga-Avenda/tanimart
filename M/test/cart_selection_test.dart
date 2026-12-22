import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tokotani/core/theme/app_theme.dart';
import 'package:tokotani/models/courier.dart';
import 'package:tokotani/models/delivery_location.dart';
import 'package:tokotani/models/payment_method.dart';
import 'package:tokotani/pages/cart_page.dart';
import 'package:tokotani/providers/auth_provider.dart';
import 'package:tokotani/providers/cart_provider.dart';
import 'package:tokotani/providers/checkout_provider.dart';
import 'package:tokotani/providers/navigation_provider.dart';
import 'package:tokotani/providers/order_provider.dart';
import 'package:tokotani/services/api_service.dart';
import 'package:tokotani/widgets/product/select_checkbox.dart';

Map<String, dynamic> _cartRow({
  required int id,
  required int productId,
  required String nama,
  required int harga,
  required int jumlah,
  int stok = 10,
}) => {
  'id': id,
  'produk_id': productId,
  'nama': nama,
  'harga': harga,
  'jumlah': jumlah,
  'stok': stok,
  'satuan_jual': 'kg',
  'subtotal': harga * jumlah,
};

http.Response _jsonResponse(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  late List<Map<String, dynamic>> serverCart;
  Map<String, dynamic>? lastCheckoutPayload;
  bool failNextCheckout = false;

  setUp(() {
    ApiService.authTokenReader = () async => 'test-token';
    failNextCheckout = false;
    lastCheckoutPayload = null;
    serverCart = [
      _cartRow(id: 1, productId: 10, nama: 'Tomat Merah', harga: 12000, jumlah: 2),
      _cartRow(id: 2, productId: 20, nama: 'Bayam Hijau', harga: 5000, jumlah: 3),
    ];

    ApiService.httpClient = MockClient((request) async {
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/keranjang')) {
        final subtotal = serverCart.fold<int>(
          0,
          (sum, row) => sum + ((row['harga'] as int) * (row['jumlah'] as int)),
        );
        return _jsonResponse({
          'status': 'sukses',
          'data': {'items': serverCart, 'subtotal': subtotal},
        });
      }
      if (request.method == 'PUT' && path.contains('/keranjang/')) {
        final id = int.parse(path.split('/').last);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final row = serverCart.firstWhere((r) => r['id'] == id);
        final qty = body['jumlah'] as int;
        row['jumlah'] = qty;
        row['subtotal'] = (row['harga'] as int) * qty;
        return _jsonResponse({'status': 'sukses', 'data': row});
      }
      if (request.method == 'DELETE' && path.contains('/keranjang/')) {
        final id = int.parse(path.split('/').last);
        serverCart.removeWhere((r) => r['id'] == id);
        return _jsonResponse({'status': 'sukses', 'data': null});
      }
      if (request.method == 'POST' && path.endsWith('/checkout')) {
        lastCheckoutPayload = jsonDecode(request.body) as Map<String, dynamic>;
        if (failNextCheckout) {
          return _jsonResponse({
            'status': 'gagal',
            'code': 422,
            'message': 'Stok tidak mencukupi.',
          }, 422);
        }
        return _jsonResponse({
          'status': 'sukses',
          'data': {
            'id': 99,
            'nama_penerima': 'Budi',
            'alamat_penerima': 'Jl. Mawar No. 1',
            'kurir_id': 1,
            'payment_method_id': 1,
            'subtotal': 24000,
            'ongkir': 10000,
            'total_harga': 34000,
            'status': 'menunggu_pembayaran',
            'tanggal_antar': '2026-12-23',
            'items': [],
          },
        }, 201);
      }
      return _jsonResponse({'status': 'sukses', 'data': []});
    });
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  test('selection state: satu produk, semua, batal semua, sebagian, count, quantity, subtotal', () async {
    final cart = CartProvider();
    await cart.loadCart(force: true);

    // Default: semua item tersedia terpilih otomatis
    expect(cart.isAllSelected, isTrue);
    expect(cart.isPartiallySelected, isFalse);
    expect(cart.selectedCount, 2);
    expect(cart.selectedQuantity, 5);
    expect(cart.selectedSubtotal, 39000);

    // Batalkan semua pilihan
    cart.clearSelection();
    expect(cart.hasSelection, isFalse);
    expect(cart.isAllSelected, isFalse);
    expect(cart.isPartiallySelected, isFalse);
    expect(cart.selectedCount, 0);
    expect(cart.selectedQuantity, 0);
    expect(cart.selectedSubtotal, 0);

    // Pilih satu produk (sebagian terpilih / indeterminate)
    cart.toggleSelection(1);
    expect(cart.isSelected(1), isTrue);
    expect(cart.isSelected(2), isFalse);
    expect(cart.isAllSelected, isFalse);
    expect(cart.isPartiallySelected, isTrue);
    expect(cart.selectedCount, 1);
    expect(cart.selectedQuantity, 2);
    expect(cart.selectedSubtotal, 24000);

    // Pilih semua kembali
    cart.selectAll();
    expect(cart.isAllSelected, isTrue);
    expect(cart.isPartiallySelected, isFalse);
    expect(cart.selectedCount, 2);
    expect(cart.selectedQuantity, 5);
    expect(cart.selectedSubtotal, 39000);
  });

  test('perubahan kuantitas dan penghapusan produk terpilih vs tidak terpilih', () async {
    final cart = CartProvider();
    await cart.loadCart(force: true);

    // Pilih hanya item 1
    cart.clearSelection();
    cart.toggleSelection(1);

    // Ubah kuantitas item 1 dari 2 -> 4 (subtotal 48.000)
    await cart.updateItem(1, 4);
    expect(cart.selectedQuantity, 4);
    expect(cart.selectedSubtotal, 48000);

    // Hapus produk TIDAK terpilih (item 2) -> pilihan item 1 tidak berubah
    await cart.removeItem(2);
    expect(cart.items.length, 1);
    expect(cart.selectedCount, 1);
    expect(cart.isSelected(1), isTrue);
    expect(cart.isAllSelected, isTrue);
    expect(cart.isPartiallySelected, isFalse);
    expect(cart.selectedSubtotal, 48000);

    // Hapus produk terpilih (item 1) -> selection state ikut kosong
    await cart.removeItem(1);
    expect(cart.items, isEmpty);
    expect(cart.selectedCount, 0);
    expect(cart.selectedQuantity, 0);
    expect(cart.selectedSubtotal, 0);
    expect(cart.hasSelection, isFalse);
  });

  test('checkout hanya mengirim produk terpilih dan gagal checkout menjaga isi keranjang', () async {
    final cart = CartProvider();
    final auth = AuthProvider();
    final orders = OrderProvider();
    await cart.loadCart(force: true);

    cart.clearSelection();
    cart.toggleSelection(1);

    const courier = Courier(id: 1, nama: 'Kurir Toko', tarif: 10000);
    const payment = PaymentMethod(id: 1, nama: 'Transfer Bank');
    const location = DeliveryLocation(
      latitude: -7.98,
      longitude: 112.63,
      address: 'Jl. Mawar No. 1',
    );
    final checkout = CheckoutProvider(cart, auth, orders);
    checkout.selectCourier(courier);
    checkout.selectPayment(payment);
    checkout.setDeliveryLocation(location);

    // Skenario gagal checkout: keranjang tidak boleh hilang
    failNextCheckout = true;
    final failed = await checkout.submit(
      recipient: 'Budi',
      address: 'Jl. Mawar No. 1',
      location: location,
      courier: courier,
      payment: payment,
    );
    expect(failed, isNull);
    expect(cart.items.length, 2);
    expect(cart.selectedCount, 1);
    expect(lastCheckoutPayload?['items'], [
      {'product_id': 10, 'quantity': 2},
    ]);

    // Skenario berhasil checkout: hanya item terpilih yang dikirim
    failNextCheckout = false;
    final created = await checkout.submit(
      recipient: 'Budi',
      address: 'Jl. Mawar No. 1',
      location: location,
      courier: courier,
      payment: payment,
    );
    expect(created, isNotNull);
    expect(lastCheckoutPayload?['items'], [
      {'product_id': 10, 'quantity': 2},
    ]);
  });

  testWidgets('CartPage menampilkan indikator indeterminate saat sebagian produk dipilih', (tester) async {
    final cart = CartProvider();
    await cart.loadCart(force: true);
    cart.toggleSelection(2); // sisakan item 1 saja

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CartProvider>.value(value: cart),
          ChangeNotifierProvider<NavigationProvider>(create: (_) => NavigationProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const CartPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final selectAllCheckbox = tester.widget<SelectCheckbox>(
      find.byWidgetPredicate(
        (w) => w is SelectCheckbox && w.label == 'Pilih semua produk',
      ),
    );
    expect(selectAllCheckbox.selected, isFalse);
    expect(selectAllCheckbox.indeterminate, isTrue);
    expect(find.byKey(const ValueKey<String>('indeterminate')), findsOneWidget);
    expect(find.text('Checkout (1)'), findsOneWidget);
  });
}

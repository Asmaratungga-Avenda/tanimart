import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tokotani/core/theme/app_theme.dart';
import 'package:tokotani/models/order.dart';
import 'package:tokotani/models/payment_method.dart';
import 'package:tokotani/pages/order_detail_page.dart';
import 'package:tokotani/pages/bank_selection_page.dart';
import 'package:tokotani/providers/order_provider.dart';
import 'package:tokotani/providers/payment_provider.dart';
import 'package:tokotani/services/api_service.dart';

void main() {
  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  testWidgets('detail pesanan menampilkan seluruh payment attempt', (
    tester,
  ) async {
    ApiService.authTokenReader = () async => null;
    ApiService.httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/pesanan/7/pembayaran')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'status': 'sukses',
            'code': '200',
            'message': 'ok',
            'data': {
              'payment': {
                'id': 2,
                'order_id': 7,
                'provider': 'midtrans',
                'midtrans_order_id': 'TM-7-2-LATEST',
                'midtrans_transaction_id': 'tx-bni',
                'bank': 'bni',
                'bank_name': 'BNI',
                'payment_type': 'bank_transfer',
                'payment_type_label': 'Virtual Account',
                'status': 'pending',
                'status_label': 'Menunggu Pembayaran',
                'gross_amount': 25000,
                'va_number': '2233445566',
                'bill_key': null,
                'biller_code': null,
                'transaction_time': '2026-12-13T11:30:00+07:00',
                'expiry_time': '2026-12-14T11:30:00+07:00',
                'paid_at': null,
                'instructions': const [],
              },
              'history': [
                {
                  'id': 2,
                  'order_id': 7,
                  'provider': 'midtrans',
                  'midtrans_order_id': 'TM-7-2-LATEST',
                  'midtrans_transaction_id': 'tx-bni',
                  'bank': 'bni',
                  'bank_name': 'BNI',
                  'payment_type': 'bank_transfer',
                  'payment_type_label': 'Virtual Account',
                  'status': 'pending',
                  'status_label': 'Menunggu Pembayaran',
                  'gross_amount': 25000,
                  'va_number': '2233445566',
                  'bill_key': null,
                  'biller_code': null,
                  'transaction_time': '2026-12-13T11:30:00+07:00',
                  'expiry_time': '2026-12-14T11:30:00+07:00',
                  'paid_at': null,
                  'instructions': const [],
                },
                {
                  'id': 1,
                  'order_id': 7,
                  'provider': 'midtrans',
                  'midtrans_order_id': 'TM-7-1-OLD',
                  'midtrans_transaction_id': 'tx-bca',
                  'bank': 'bca',
                  'bank_name': 'BCA',
                  'payment_type': 'bank_transfer',
                  'payment_type_label': 'Virtual Account',
                  'status': 'expire',
                  'status_label': 'Pembayaran Kedaluwarsa',
                  'gross_amount': 25000,
                  'va_number': '1122334455',
                  'bill_key': null,
                  'biller_code': null,
                  'transaction_time': '2026-12-12T11:30:00+07:00',
                  'expiry_time': '2026-12-13T11:30:00+07:00',
                  'paid_at': null,
                  'instructions': const [],
                },
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      return http.Response(
        jsonEncode({
          'success': true,
          'status': 'sukses',
          'code': '200',
          'message': 'ok',
          'data': {
            'id': 7,
            'nama_penerima': 'Penerima Uji',
            'alamat_penerima': 'Alamat Uji',
            'kurir_id': 1,
            'payment_method_id': 1,
            'subtotal': 20000,
            'ongkir': 5000,
            'total_harga': 25000,
            'status': 'menunggu_pembayaran',
            'tanggal_antar': '2026-12-14',
            'items': const [],
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    const order = OrderModel(
      id: 7,
      namaPenerima: 'Penerima Uji',
      alamatPenerima: 'Alamat Uji',
      kurirId: 1,
      paymentMethodId: 1,
      paymentMethod: PaymentMethod(id: 1, nama: 'Transfer Bank', aktif: true),
      subtotal: 20000,
      ongkir: 5000,
      totalHarga: 25000,
      status: 'menunggu_pembayaran',
      tanggalAntar: '2026-12-14',
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => OrderProvider()),
          ChangeNotifierProvider(create: (_) => PaymentProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: OrderDetailPage(orderId: 7, initialOrder: order),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Riwayat Pembayaran Midtrans'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Riwayat Pembayaran Midtrans'), findsOneWidget);
    expect(find.text('BNI'), findsWidgets);
    expect(find.text('BCA'), findsWidgets);
    expect(find.text('Terbaru'), findsOneWidget);
    expect(find.text('Pembayaran Kedaluwarsa'), findsWidgets);
  });

  testWidgets('pemilihan bank menampilkan kelima wordmark backend', (
    tester,
  ) async {
    ApiService.authTokenReader = () async => null;
    ApiService.httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/pembayaran/banks')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'status': 'sukses',
            'code': '200',
            'message': 'ok',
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
                {
                  'code': 'bni',
                  'name': 'BNI',
                  'type': 'Virtual Account',
                  'payment_type': 'bank_transfer',
                  'aktif': true,
                },
                {
                  'code': 'bri',
                  'name': 'BRI',
                  'type': 'Virtual Account',
                  'payment_type': 'bank_transfer',
                  'aktif': true,
                },
                {
                  'code': 'mandiri',
                  'name': 'Mandiri',
                  'type': 'Bill Payment',
                  'payment_type': 'echannel',
                  'aktif': true,
                },
                {
                  'code': 'permata',
                  'name': 'Permata',
                  'type': 'Virtual Account',
                  'payment_type': 'bank_transfer',
                  'aktif': true,
                },
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }

      return http.Response(
        jsonEncode({
          'success': true,
          'status': 'sukses',
          'code': '200',
          'message': 'ok',
          'data': {'payment': null, 'history': const []},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    const order = OrderModel(
      id: 7,
      namaPenerima: 'Penerima Uji',
      alamatPenerima: 'Alamat Uji',
      kurirId: 1,
      paymentMethodId: 1,
      subtotal: 20000,
      ongkir: 5000,
      totalHarga: 25000,
      status: 'menunggu_pembayaran',
      tanggalAntar: '2026-12-14',
    );

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => PaymentProvider(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: const BankSelectionPage(order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BCA'), findsWidgets);
    expect(find.text('BNI'), findsWidgets);
    expect(find.text('BRI'), findsWidgets);
    expect(find.text('Mandiri'), findsWidgets);
    expect(find.text('Permata'), findsWidgets);
  });
}

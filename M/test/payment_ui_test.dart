import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:tokotani/core/theme/app_theme.dart';
import 'package:tokotani/models/order.dart';
import 'package:tokotani/models/payment_transaction.dart';
import 'package:tokotani/pages/payment_instruction_page.dart';
import 'package:tokotani/providers/payment_provider.dart';
import 'package:tokotani/services/api_service.dart';

const _order = OrderModel(
  id: 11,
  namaPenerima: 'Penerima Uji',
  alamatPenerima: 'Alamat Uji',
  kurirId: 1,
  paymentMethodId: 1,
  subtotal: 120000,
  ongkir: 5000,
  totalHarga: 125000,
  status: 'menunggu_pembayaran',
  tanggalAntar: '2026-12-14',
);

PaymentTransactionModel _payment({
  String bank = 'bca',
  String bankName = 'BCA',
  String status = 'pending',
  String statusLabel = 'Menunggu Pembayaran',
  String? vaNumber = '8808123456789012',
  String? billerCode,
  String? billKey,
  String paymentType = 'bank_transfer',
  String paymentTypeLabel = 'Virtual Account',
  List<String> instructions = const [],
}) {
  return PaymentTransactionModel(
    id: 1,
    orderId: _order.id,
    provider: 'midtrans',
    bank: bank,
    bankName: bankName,
    paymentType: paymentType,
    paymentTypeLabel: paymentTypeLabel,
    status: status,
    statusLabel: statusLabel,
    grossAmount: 125000,
    vaNumber: vaNumber,
    billerCode: billerCode,
    billKey: billKey,
    transactionTime: DateTime.now().toIso8601String(),
    expiryTime: DateTime.now().add(const Duration(hours: 23)).toIso8601String(),
    instructions: instructions,
  );
}

void main() {
  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  Future<void> pumpInstruction(
    WidgetTester tester,
    PaymentTransactionModel payment,
  ) async {
    ApiService.authTokenReader = () async => null;
    ApiService.httpClient = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': true,
          'status': 'sukses',
          'code': '200',
          'message': 'ok',
          'data': {'payment': null, 'history': const []},
        }),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [ChangeNotifierProvider(create: (_) => PaymentProvider())],
        child: MaterialApp(
          theme: AppTheme.light,
          home: PaymentInstructionPage(order: _order, initialPayment: payment),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('nomor VA tampil sebagai fokus dan dapat disalin', (
    tester,
  ) async {
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = '${call.arguments['text']}';
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await pumpInstruction(tester, _payment());

    expect(find.text('Nomor Virtual Account'), findsOneWidget);
    expect(find.text('8808123456789012'), findsOneWidget);
    expect(find.text('Total yang harus dibayar'), findsOneWidget);

    await tester.tap(find.text('Salin'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(copied, '8808123456789012');
    expect(find.text('Tersalin'), findsOneWidget);
    expect(find.text('Nomor Virtual Account disalin'), findsOneWidget);
  });

  testWidgets('hitungan waktu memakai format jam-menit-detik', (tester) async {
    await pumpInstruction(tester, _payment());

    final countdown = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          widget.data != null &&
          RegExp(r'^\d{2}:\d{2}:\d{2}$').hasMatch(widget.data!),
    );
    expect(countdown, findsOneWidget);
    expect(find.text('Sisa waktu'), findsOneWidget);
  });

  testWidgets('Mandiri menampilkan Biller Code dan Bill Key', (tester) async {
    await pumpInstruction(
      tester,
      _payment(
        bank: 'mandiri',
        bankName: 'Mandiri',
        paymentType: 'echannel',
        paymentTypeLabel: 'Bill Payment',
        vaNumber: null,
        billerCode: '70012',
        billKey: '889900112233',
      ),
    );

    expect(find.text('Biller Code'), findsOneWidget);
    expect(find.text('70012'), findsOneWidget);
    expect(find.text('Bill Key'), findsOneWidget);
    expect(find.text('889900112233'), findsOneWidget);
    expect(find.text('Nomor Virtual Account'), findsNothing);
  });

  testWidgets(
    'status kedaluwarsa menonaktifkan nomor lama dan menawarkan bayar ulang',
    (tester) async {
      await pumpInstruction(
        tester,
        _payment(status: 'expire', statusLabel: 'Pembayaran Kedaluwarsa'),
      );

      expect(find.text('Pembayaran Kedaluwarsa'), findsWidgets);
      expect(find.text('8808123456789012'), findsNothing);
      expect(find.text('Bayar Ulang'), findsOneWidget);
      expect(find.text('Kembali ke Pesanan'), findsOneWidget);
    },
  );

  testWidgets('status berhasil tidak menampilkan tombol refresh', (
    tester,
  ) async {
    await pumpInstruction(
      tester,
      _payment(status: 'settlement', statusLabel: 'Pembayaran Berhasil'),
    );

    expect(find.text('Pembayaran Berhasil'), findsWidgets);
    expect(find.text('Refresh Status'), findsNothing);
    expect(find.text('Kembali ke Pesanan'), findsOneWidget);
  });
}

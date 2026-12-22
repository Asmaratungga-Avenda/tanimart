import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:tokotani/core/theme/app_theme.dart';
import 'package:tokotani/models/order.dart';
import 'package:tokotani/pages/order_detail_page.dart';
import 'package:tokotani/providers/order_provider.dart';
import 'package:tokotani/providers/payment_provider.dart';
import 'package:tokotani/services/api_service.dart';
import 'package:tokotani/widgets/delivery_tracking_panel.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _snapshot({
  String status = 'dikirim',
  double progress = 37.5,
  double currentLatitude = -7.985,
}) => {
  'order_id': 17,
  'status': status,
  'origin': {
    'label': 'Gudang TaniMart',
    'latitude': -7.9868,
    'longitude': 112.6195,
  },
  'destination': {
    'label': 'Alamat pelanggan',
    'latitude': -7.99,
    'longitude': 112.63,
  },
  'current_position': {'latitude': currentLatitude, 'longitude': 112.625},
  'progress_percentage': progress,
  'estimated_remaining_seconds': status == 'dikirim' ? 30 : 0,
  'started_at': '2026-12-22T10:00:00+07:00',
  'estimated_arrival_at': '2026-12-22T10:00:30+07:00',
  'is_simulation': true,
};

Widget _panel({String orderStatus = 'dikirim'}) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: DeliveryTrackingPanel(orderId: 17, orderStatus: orderStatus),
    ),
  ),
);

const _processingOrder = OrderModel(
  id: 17,
  namaPenerima: 'Pelanggan Uji',
  alamatPenerima: 'Alamat pelanggan',
  kurirId: 1,
  paymentMethodId: 1,
  subtotal: 1000,
  ongkir: 100,
  totalHarga: 1100,
  status: 'diproses',
  tanggalAntar: '2026-12-22',
);

Widget _orderDetailPage() => MultiProvider(
  providers: [
    ChangeNotifierProvider(create: (_) => OrderProvider()),
    ChangeNotifierProvider(create: (_) => PaymentProvider()),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    home: const OrderDetailPage(orderId: 17, initialOrder: _processingOrder),
  ),
);

Map<String, dynamic> _orderResponse(String status) => {
  'id': 17,
  'nama_penerima': 'Pelanggan Uji',
  'alamat_penerima': 'Alamat pelanggan',
  'kurir_id': 1,
  'payment_method_id': 1,
  'subtotal': 1000,
  'ongkir': 100,
  'total_harga': 1100,
  'status': status,
  'tanggal_antar': '2026-12-22',
  'items': [],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ApiService.authTokenReader = () async => 'tracking-token';
    ApiService.httpClient = http.Client();
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  test(
    'tracking API uses authenticated GET and parses the data envelope',
    () async {
      String? authorization;
      ApiService.httpClient = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, endsWith('/pesanan/17/tracking'));
        authorization = request.headers.entries
            .firstWhere((entry) => entry.key.toLowerCase() == 'authorization')
            .value;
        return _json({'status': 'sukses', 'data': _snapshot()});
      });

      final tracking = await ApiService.getDeliveryTracking(17);

      expect(tracking.orderId, 17);
      expect(tracking.progressPercentage, 37.5);
      expect(authorization, 'Bearer tracking-token');
    },
  );

  test('tracking API reports server and invalid-response errors', () async {
    ApiService.httpClient = MockClient(
      (_) async => _json({
        'status': 'gagal',
        'message': 'Tracking aktif setelah pesanan dikirim.',
        'data': null,
      }, 409),
    );
    await expectLater(
      ApiService.getDeliveryTracking(17),
      throwsA(
        isA<ApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          409,
        ),
      ),
    );

    ApiService.httpClient = MockClient(
      (_) async => _json({
        'status': 'sukses',
        'data': {'status': 'dikirim'},
      }),
    );
    await expectLater(
      ApiService.getDeliveryTracking(17),
      throwsA(
        isA<ApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          502,
        ),
      ),
    );
  });

  test(
    'tracking is hidden until shipped and shown for shipped/final statuses',
    () {
      for (final status in ['menunggu_pembayaran', 'diproses', 'dibatalkan']) {
        expect(
          DeliveryTrackingPanel.shouldShowForOrderStatus(status),
          isFalse,
          reason: status,
        );
      }
      for (final status in ['dikirim', 'tiba', 'selesai']) {
        expect(
          DeliveryTrackingPanel.shouldShowForOrderStatus(status),
          isTrue,
          reason: status,
        );
      }
    },
  );

  testWidgets(
    'detail page reveals tracking after status refreshes to shipped',
    (tester) async {
      var detailCalls = 0;
      var trackingCalls = 0;
      ApiService.httpClient = MockClient((request) async {
        final path = request.url.path;
        if (path.endsWith('/pesanan/17') && request.method == 'GET') {
          detailCalls++;
          final status = detailCalls == 1 ? 'diproses' : 'dikirim';
          return _json({'status': 'sukses', 'data': _orderResponse(status)});
        }
        if (path.endsWith('/pesanan/17/tracking')) {
          trackingCalls++;
          return _json({'status': 'sukses', 'data': _snapshot()});
        }
        if (path.endsWith('/pesanan/17/dokumentasi')) {
          return _json({'status': 'sukses', 'data': []});
        }
        if (path.endsWith('/pesanan/17/pembayaran')) {
          return _json({
            'status': 'sukses',
            'data': {'payment': null, 'history': []},
          });
        }
        return _json({'status': 'sukses', 'data': []});
      });

      await tester.pumpWidget(_orderDetailPage());
      await tester.pump();
      await tester.pump();
      expect(detailCalls, 1);
      expect(find.text('Simulasi Pengiriman'), findsNothing);

      await tester.pump(OrderDetailPage.statusRefreshInterval);
      await tester.pump();
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(detailCalls, 2);
      expect(trackingCalls, 1);
      expect(find.text('Simulasi Pengiriman'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('loading then displays backend progress and current marker', (
    tester,
  ) async {
    ApiService.httpClient = MockClient(
      (_) async => _json({'status': 'sukses', 'data': _snapshot()}),
    );

    await tester.pumpWidget(_panel());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    await tester.pump();

    expect(find.text('Simulasi Pengiriman'), findsOneWidget);
    expect(find.text('37.5%'), findsOneWidget);
    expect(find.text('Gudang TaniMart'), findsOneWidget);
    final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
    expect(markerLayer.markers.last.point, const LatLng(-7.985, 112.625));
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrival and completion place the marker at the destination', (
    tester,
  ) async {
    for (final status in ['tiba', 'selesai']) {
      var calls = 0;
      ApiService.httpClient = MockClient((_) async {
        calls++;
        return _json({
          'status': 'sukses',
          'data': _snapshot(status: status, progress: 100, currentLatitude: 0),
        });
      });

      await tester.pumpWidget(_panel(orderStatus: status));
      await tester.pump();
      await tester.pump();

      expect(
        find.text(status == 'tiba' ? 'Pesanan Tiba' : 'Selesai'),
        findsOneWidget,
      );
      final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(markerLayer.markers.last.point, const LatLng(-7.99, 112.63));
      await tester.pump(const Duration(seconds: 10));
      expect(calls, 1, reason: 'Status $status tidak boleh dipolling.');
      ApiService.httpClient.close();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing coordinates show a map-unavailable message', (
    tester,
  ) async {
    final snapshot = _snapshot()
      ..['origin'] = {'label': 'Gudang TaniMart'}
      ..['destination'] = null;
    ApiService.httpClient = MockClient(
      (_) async => _json({'status': 'sukses', 'data': snapshot}),
    );

    await tester.pumpWidget(_panel());
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Peta belum tersedia'), findsOneWidget);
    expect(find.byType(FlutterMap), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('API failure is shown with a retry action', (tester) async {
    ApiService.httpClient = MockClient(
      (_) async => _json({
        'status': 'gagal',
        'message': 'Tracking aktif setelah pesanan dikirim.',
        'data': null,
      }, 409),
    );

    await tester.pumpWidget(_panel());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump();
    await tester.pump();

    expect(
      find.text('Tracking aktif setelah pesanan dikirim.'),
      findsOneWidget,
    );
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('polling stops when the backend reports a terminal status', (
    tester,
  ) async {
    for (final terminalStatus in ['tiba', 'selesai']) {
      var calls = 0;
      ApiService.httpClient = MockClient((_) async {
        calls++;
        final status = calls == 1 ? 'dikirim' : terminalStatus;
        return _json({
          'status': 'sukses',
          'data': _snapshot(status: status, progress: calls == 1 ? 10 : 100),
        });
      });

      await tester.pumpWidget(_panel());
      await tester.pump();
      await tester.pump();
      expect(calls, 1);

      await tester.pump(DeliveryTrackingPanel.pollInterval);
      await tester.pump();
      await tester.pump();
      expect(calls, 2);
      expect(
        find.text(terminalStatus == 'tiba' ? 'Pesanan Tiba' : 'Selesai'),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 10));
      expect(calls, 2);
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const SizedBox.shrink()),
      );
      ApiService.httpClient.close();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('failed initial tracking request retries without overlap', (
    tester,
  ) async {
    final firstResponse = Completer<http.Response>();
    final secondResponse = Completer<http.Response>();
    var calls = 0;
    var activeRequests = 0;
    var maxActiveRequests = 0;
    ApiService.httpClient = MockClient((request) async {
      if (!request.url.path.endsWith('/pesanan/17/tracking')) {
        return _json({'status': 'sukses', 'data': []});
      }
      calls++;
      activeRequests++;
      if (activeRequests > maxActiveRequests) {
        maxActiveRequests = activeRequests;
      }
      try {
        if (calls == 1) return await firstResponse.future;
        return await secondResponse.future;
      } finally {
        activeRequests--;
      }
    });

    await tester.pumpWidget(_panel());
    await tester.pump();
    await tester.pump();
    expect(calls, 1);
    expect(activeRequests, 1);

    firstResponse.complete(
      _json({
        'status': 'gagal',
        'message': 'Sambungan sementara gagal.',
        'data': null,
      }, 503),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Sambungan sementara gagal.'), findsOneWidget);

    await tester.pump(DeliveryTrackingPanel.pollInterval);
    await tester.pump();
    expect(calls, 2);
    expect(activeRequests, 1);

    await tester.pump(DeliveryTrackingPanel.pollInterval);
    expect(calls, 2);
    expect(maxActiveRequests, 1);

    secondResponse.complete(_json({'status': 'sukses', 'data': _snapshot()}));
    await tester.pump();
    await tester.pump();
    expect(find.text('37.5%'), findsOneWidget);
    expect(activeRequests, 0);
    expect(maxActiveRequests, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('polling timer is cancelled when the panel is disposed', (
    tester,
  ) async {
    var calls = 0;
    ApiService.httpClient = MockClient((_) async {
      calls++;
      return _json({'status': 'sukses', 'data': _snapshot()});
    });

    await tester.pumpWidget(_panel());
    await tester.pump();
    await tester.pump();
    expect(calls, 1);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SizedBox.shrink()),
    );
    await tester.pump(const Duration(seconds: 10));
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposing during a request prevents post-dispose updates', (
    tester,
  ) async {
    final pendingResponse = Completer<http.Response>();
    var calls = 0;
    ApiService.httpClient = MockClient((_) async {
      calls++;
      return pendingResponse.future;
    });

    await tester.pumpWidget(_panel());
    await tester.pump();
    await tester.pump();
    expect(calls, 1);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SizedBox.shrink()),
    );
    pendingResponse.complete(_json({'status': 'sukses', 'data': _snapshot()}));
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));

    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });

  for (final size in [const Size(320, 800), const Size(1280, 900)]) {
    testWidgets('tracking layout fits on $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      ApiService.httpClient = MockClient(
        (_) async => _json({
          'status': 'sukses',
          'data': _snapshot(status: 'tiba', progress: 100),
        }),
      );

      await tester.pumpWidget(_panel(orderStatus: 'tiba'));
      await tester.pump();
      await tester.pump();

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}

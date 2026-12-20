import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tokotani/models/shipping_destination.dart';
import 'package:tokotani/providers/shipping_provider.dart';
import 'package:tokotani/services/api_service.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ApiService.authTokenReader = () async => 'test-token';
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
  });

  test('memuat status, mencari tujuan, dan menghitung ongkir', () async {
    final requests = <http.Request>[];
    ApiService.httpClient = MockClient((request) async {
      requests.add(request);
      if (request.method == 'GET' &&
          request.url.path.endsWith('/shipping/status')) {
        return _json({
          'status': 'sukses',
          'data': {
            'configured': true,
            'couriers': [
              {'id': 1, 'nama': 'JNE', 'kode': 'jne', 'tarif': 0, 'aktif': 1},
            ],
          },
        });
      }
      if (request.method == 'GET' &&
          request.url.path.endsWith('/shipping/destinations')) {
        return _json({
          'status': 'sukses',
          'data': [
            {
              'id': 22,
              'label': 'Bandung, Jawa Barat',
              'province_name': 'Jawa Barat',
              'city_name': 'Bandung',
              'district_name': 'Coblong',
            },
          ],
        });
      }
      if (request.method == 'POST' &&
          request.url.path.endsWith('/shipping/cost')) {
        return _json({
          'status': 'sukses',
          'data': {
            'destination_id': 22,
            'weight_gram': 1500,
            'services': [
              {
                'courier_code': 'jne',
                'courier_name': 'JNE',
                'service': 'REG',
                'description': 'Layanan Reguler',
                'cost': 12000,
                'etd': '2-3 hari',
              },
            ],
          },
        });
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final provider = ShippingProvider(searchDebounce: Duration.zero);
    await provider.loadStatus();

    expect(provider.isConfigured, isTrue);
    expect(provider.hasMappedCouriers, isTrue);
    expect(provider.couriers.single.kode, 'jne');

    provider.searchDestinations('Bandung');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(provider.destinations, hasLength(1));
    expect(provider.destinations.single.id, 22);

    provider.selectDestination(provider.destinations.single);
    await provider.loadQuotes(
      items: [
        {'product_id': 7, 'quantity': 2},
      ],
      couriers: ['jne'],
    );

    expect(provider.quoteError, isNull);
    expect(provider.weightGram, 1500);
    expect(provider.quotes.single.cost, 12000);
    expect(provider.quotes.single.label, 'JNE · REG');

    final costRequest = requests.lastWhere(
      (request) => request.url.path.endsWith('/shipping/cost'),
    );
    final body = jsonDecode(costRequest.body) as Map<String, dynamic>;
    expect(body['destination_id'], 22);
    expect(body['couriers'], ['jne']);
    expect(body['items'], [
      {'product_id': 7, 'quantity': 2},
    ]);
  });

  test(
    'pilihan quote lama dibersihkan saat layanan tidak tersedia lagi',
    () async {
      var includeReg = true;
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path.endsWith('/shipping/cost')) {
          return _json({
            'status': 'sukses',
            'data': {
              'weight_gram': 1000,
              'services': [
                if (includeReg)
                  {
                    'courier_code': 'jne',
                    'courier_name': 'JNE',
                    'service': 'REG',
                    'cost': 10000,
                  },
                {
                  'courier_code': 'jne',
                  'courier_name': 'JNE',
                  'service': 'YES',
                  'cost': 20000,
                },
              ],
            },
          });
        }
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      final provider = ShippingProvider(searchDebounce: Duration.zero);
      provider.selectDestination(
        const ShippingDestination(id: 22, label: 'Bandung'),
      );
      await provider.loadQuotes(items: const [], couriers: const ['jne']);
      provider.selectQuote(provider.quotes.first);
      expect(provider.quote?.service, 'REG');

      includeReg = false;
      await provider.loadQuotes(items: const [], couriers: const ['jne']);

      expect(provider.quotes.single.service, 'YES');
      expect(provider.quote, isNull);
    },
  );

  test('memilih tujuan membatalkan pencarian yang masih tertunda', () async {
    ApiService.httpClient = MockClient((request) async {
      return _json({
        'status': 'sukses',
        'data': [
          {'id': 22, 'label': 'Bandung, Jawa Barat', 'city_name': 'Bandung'},
        ],
      });
    });

    final provider = ShippingProvider(
      searchDebounce: const Duration(milliseconds: 50),
    );
    provider.searchDestinations('Bandung');
    expect(provider.isSearching, isTrue);

    provider.selectDestination(
      const ShippingDestination(id: 23, label: 'Cimahi, Jawa Barat'),
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(provider.isSearching, isFalse);
    expect(provider.destinations, isEmpty);
    expect(provider.query, 'Cimahi, Jawa Barat');
  });

  test(
    'tujuan baru mengabaikan quote lama yang masih dalam perjalanan',
    () async {
      final requestStarted = Completer<void>();
      final firstResponse = Completer<http.Response>();
      var costCalls = 0;

      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path.endsWith('/shipping/cost')) {
          costCalls++;
          if (costCalls == 1) {
            requestStarted.complete();
            return firstResponse.future;
          }
          return _json({
            'status': 'sukses',
            'data': {
              'weight_gram': 1000,
              'services': [
                {
                  'courier_code': 'jne',
                  'courier_name': 'JNE',
                  'service': 'REG',
                  'cost': 20000,
                },
              ],
            },
          });
        }
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      final provider = ShippingProvider();
      provider.selectDestination(
        const ShippingDestination(id: 22, label: 'Bandung'),
      );
      final pending = provider.loadQuotes(
        items: const [],
        couriers: const ['jne'],
      );
      await requestStarted.future;

      provider.selectDestination(
        const ShippingDestination(id: 23, label: 'Cimahi'),
      );
      firstResponse.complete(
        _json({
          'status': 'sukses',
          'data': {
            'weight_gram': 1000,
            'services': [
              {
                'courier_code': 'jne',
                'courier_name': 'JNE',
                'service': 'REG',
                'cost': 10000,
              },
            ],
          },
        }),
      );
      await pending;

      expect(provider.destination?.id, 23);
      expect(provider.quotes, isEmpty);
      expect(provider.isLoadingQuotes, isFalse);
    },
  );

  test(
    'layanan hanya dimuat untuk kurir terpilih dan tidak tercampur',
    () async {
      final postedCouriers = <List<dynamic>>[];
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path.endsWith('/shipping/cost')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          postedCouriers.add(body['couriers'] as List<dynamic>);
          return _json({
            'status': 'sukses',
            'data': {
              'destination_id': 22,
              'weight_gram': 1000,
              'services': [
                {
                  'courier_code': 'jne',
                  'courier_name': 'JNE',
                  'service': 'REG',
                  'cost': 12000,
                },
                {
                  'courier_code': 'pos',
                  'courier_name': 'POS',
                  'service': 'REG',
                  'cost': 15000,
                },
              ],
            },
          });
        }
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      final provider = ShippingProvider();
      provider.selectDestination(
        const ShippingDestination(id: 22, label: 'Coblong, Bandung'),
      );

      await provider.loadQuotesForCourier(courierCode: 'jne', items: const []);
      expect(provider.quotesCourierCode, 'jne');
      expect(provider.quotes, hasLength(1));
      expect(provider.quotes.single.courierCode, 'jne');
      provider.selectQuote(provider.quotes.single);

      await provider.loadQuotesForCourier(courierCode: 'pos', items: const []);
      expect(provider.quotesCourierCode, 'pos');
      expect(provider.quotes, hasLength(1));
      expect(provider.quotes.single.courierCode, 'pos');
      expect(provider.quote, isNull);
      expect(postedCouriers, [
        ['jne'],
        ['pos'],
      ]);
    },
  );

  test(
    'invalidateQuotes menghapus tarif lama tanpa menghapus tujuan',
    () async {
      ApiService.httpClient = MockClient((request) async {
        return _json({
          'status': 'sukses',
          'data': {
            'weight_gram': 1000,
            'services': [
              {
                'courier_code': 'jne',
                'courier_name': 'JNE',
                'service': 'REG',
                'cost': 12000,
              },
            ],
          },
        });
      });

      final provider = ShippingProvider();
      provider.selectDestination(
        const ShippingDestination(id: 22, label: 'Coblong, Bandung'),
      );
      await provider.loadQuotesForCourier(courierCode: 'jne', items: const []);
      provider.selectQuote(provider.quotes.single);
      expect(provider.quote, isNotNull);

      provider.invalidateQuotes();

      expect(provider.destination?.id, 22);
      expect(provider.quotes, isEmpty);
      expect(provider.quote, isNull);
      expect(provider.quotesCourierCode, isNull);
      expect(provider.weightGram, 0);
    },
  );

  test('pencarian beberapa lokasi mengembalikan id yang berbeda', () async {
    ApiService.httpClient = MockClient((request) async {
      final query = request.url.queryParameters['search'];
      final data = switch (query) {
        'Tanjungrejo' => [
          {'id': 46776, 'label': 'Tanjungrejo, Sukun, Kota Malang'},
        ],
        'Bandung' => [
          {'id': 22, 'label': 'Coblong, Kota Bandung'},
        ],
        'Surabaya' => [
          {'id': 444, 'label': 'Gubeng, Kota Surabaya'},
        ],
        _ => const <Map<String, dynamic>>[],
      };
      return _json({'status': 'sukses', 'data': data});
    });

    final provider = ShippingProvider(searchDebounce: Duration.zero);
    const expectedIds = {'Tanjungrejo': 46776, 'Bandung': 22, 'Surabaya': 444};

    for (final entry in expectedIds.entries) {
      provider.searchDestinations(entry.key);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(provider.destinations.single.id, entry.value);
      expect(provider.destinations.single.label, contains(entry.key));
    }
  });

  test('respons pencarian lokasi lama tidak menimpa lokasi terbaru', () async {
    final oldRequestStarted = Completer<void>();
    final oldResponse = Completer<http.Response>();
    var searchCalls = 0;

    ApiService.httpClient = MockClient((request) async {
      if (request.url.path.endsWith('/shipping/destinations')) {
        searchCalls++;
        if (searchCalls == 1) {
          oldRequestStarted.complete();
          return oldResponse.future;
        }
        return _json({
          'status': 'sukses',
          'data': [
            {'id': 444, 'label': 'Gubeng, Kota Surabaya'},
          ],
        });
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final provider = ShippingProvider(searchDebounce: Duration.zero);
    provider.searchDestinations('Bandung');
    await oldRequestStarted.future;
    provider.searchDestinations('Surabaya');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(provider.destinations.single.id, 444);

    oldResponse.complete(
      _json({
        'status': 'sukses',
        'data': [
          {'id': 22, 'label': 'Coblong, Kota Bandung'},
        ],
      }),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(provider.destinations.single.id, 444);
    expect(provider.destinations.single.label, contains('Surabaya'));
  });

  test('tujuan berbeda mengirim destination_id yang sesuai', () async {
    final postedDestinationIds = <int>[];
    ApiService.httpClient = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path.endsWith('/shipping/cost')) {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        final destinationId = body['destination_id'] as int;
        postedDestinationIds.add(destinationId);
        return _json({
          'status': 'sukses',
          'data': {
            'destination_id': destinationId,
            'weight_gram': 1000,
            'services': [
              {
                'courier_code': 'jne',
                'courier_name': 'JNE',
                'service': 'REG',
                'cost': destinationId == 46776 ? 8000 : 15000,
              },
            ],
          },
        });
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final provider = ShippingProvider();
    const destinations = [
      ShippingDestination(id: 46776, label: 'Tanjungrejo, Sukun, Kota Malang'),
      ShippingDestination(id: 22, label: 'Coblong, Kota Bandung'),
      ShippingDestination(id: 444, label: 'Gubeng, Kota Surabaya'),
    ];

    for (final destination in destinations) {
      provider.selectDestination(destination);
      await provider.loadQuotes(items: const [], couriers: const ['jne']);
      expect(provider.destination?.id, destination.id);
    }

    expect(postedDestinationIds, [46776, 22, 444]);
  });
}

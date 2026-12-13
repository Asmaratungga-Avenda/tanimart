import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:tokotani/models/administrative_address.dart';
import 'package:tokotani/models/destination_resolution.dart';
import 'package:tokotani/providers/location_picker_provider.dart';
import 'package:tokotani/services/api_service.dart';
import 'package:tokotani/services/location_service.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

http.Response _matched({
  required int id,
  required String label,
  required String city,
}) {
  return _json({
    'status': 'sukses',
    'data': {
      'matched': true,
      'reason': null,
      'query': city,
      'destination': {
        'id': id,
        'label': label,
        'province_name': 'Jawa Timur',
        'city_name': city,
        'district_name': 'Sukun',
        'subdistrict_name': 'Tanjungrejo',
        'zip_code': '65147',
      },
      'suggestions': [],
      'message': 'Tujuan pengiriman cocok otomatis.',
    },
  });
}

class _FakeLocationService extends LocationService {
  _FakeLocationService({required this.detailFor, this.delayFor});

  final AdministrativeAddress Function(LatLng point) detailFor;
  final Duration Function(LatLng point)? delayFor;

  @override
  Future<AdministrativeAddress> reverseGeocodeDetails(
    double latitude,
    double longitude,
  ) async {
    final point = LatLng(latitude, longitude);
    final delay = delayFor?.call(point);
    if (delay != null) {
      await Future<void>.delayed(delay);
    }
    return detailFor(point);
  }
}

const _malang = AdministrativeAddress(
  address: 'Tanjungrejo, Kec. Sukun, Kota Malang, Jawa Timur 65147',
  village: 'Tanjungrejo',
  district: 'Sukun',
  city: 'Kota Malang',
  province: 'Jawa Timur',
  postalCode: '65147',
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

  test(
    'marker otomatis menghasilkan destination tanpa pencarian manual',
    () async {
      Map<String, dynamic>? resolveBody;
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'POST' &&
            request.url.path.endsWith('/shipping/resolve-destination')) {
          resolveBody = jsonDecode(request.body) as Map<String, dynamic>;
          return _matched(
            id: 46776,
            label: 'TANJUNGREJO, SUKUN, MALANG, JAWA TIMUR, 65147',
            city: 'MALANG',
          );
        }
        return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
      });

      final provider = LocationPickerProvider(
        locationService: _FakeLocationService(detailFor: (_) => _malang),
        matchDebounce: Duration.zero,
      );
      addTearDown(provider.dispose);

      provider.updateCenter(const LatLng(-7.9897924, 112.6138542));
      await Future<void>.delayed(const Duration(milliseconds: 100));

      expect(resolveBody?['city'], 'Kota Malang');
      expect(resolveBody?['village'], 'Tanjungrejo');
      expect(provider.isResolvingAddress, isFalse);
      expect(provider.isMatchingDestination, isFalse);
      expect(
        provider.destinationResolution?.status,
        DestinationMatchStatus.matched,
      );
      expect(provider.matchedDestination?.id, 46776);
    },
  );

  test('pencocokan gagal tetap menyediakan jalur pencarian manual', () async {
    ApiService.httpClient = MockClient((request) async {
      if (request.method == 'POST' &&
          request.url.path.endsWith('/shipping/resolve-destination')) {
        return _json({
          'status': 'sukses',
          'data': {
            'matched': false,
            'reason': 'invalid_region',
            'query': 'Tanjungrejo',
            'destination': null,
            'suggestions': [],
            'message':
                'Hasil pencarian tidak cocok. Pilih tujuan secara manual.',
          },
        });
      }
      return _json({'status': 'gagal', 'message': 'Tidak ditemukan'}, 404);
    });

    final provider = LocationPickerProvider(
      locationService: _FakeLocationService(detailFor: (_) => _malang),
      matchDebounce: Duration.zero,
    );
    addTearDown(provider.dispose);

    provider.updateCenter(const LatLng(-7.9897924, 112.6138542));
    await Future<void>.delayed(const Duration(milliseconds: 100));

    expect(provider.matchedDestination, isNull);
    expect(provider.destinationResolution?.isMatched, isFalse);
    expect(provider.destinationResolution?.message, isNotEmpty);
    expect(provider.canConfirm, isTrue);
  });

  test(
    'perubahan lokasi cepat tidak memakai destination dari request lama',
    () async {
      ApiService.httpClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (body['city'] == 'Kota Surabaya') {
          return _matched(
            id: 69239,
            label: 'KETABANG, GENTENG, SURABAYA, JAWA TIMUR, 60272',
            city: 'SURABAYA',
          );
        }
        return _matched(
          id: 46776,
          label: 'TANJUNGREJO, SUKUN, MALANG, JAWA TIMUR, 65147',
          city: 'MALANG',
        );
      });

      const malangPoint = LatLng(-7.9897924, 112.6138542);
      const surabayaPoint = LatLng(-7.2575, 112.7521);

      final provider = LocationPickerProvider(
        locationService: _FakeLocationService(
          delayFor: (point) => point == malangPoint
              ? const Duration(milliseconds: 180)
              : const Duration(milliseconds: 10),
          detailFor: (point) => point == malangPoint
              ? _malang
              : const AdministrativeAddress(
                  address: 'Ketabang, Genteng, Surabaya, Jawa Timur 60136',
                  village: 'Ketabang',
                  district: 'Genteng',
                  city: 'Kota Surabaya',
                  province: 'Jawa Timur',
                  postalCode: '60136',
                ),
        ),
        matchDebounce: Duration.zero,
      );
      addTearDown(provider.dispose);

      provider.updateCenter(malangPoint);
      provider.updateCenter(surabayaPoint);
      await Future<void>.delayed(const Duration(milliseconds: 300));

      expect(provider.matchedDestination?.id, 69239);
      expect(provider.matchedDestination?.cityName, 'SURABAYA');
    },
  );
}

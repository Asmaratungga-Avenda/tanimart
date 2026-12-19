import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tokotani/services/location_service.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Paksa jalur Nominatim (bukan plugin geocoding) agar respons dapat diuji.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    LocationService.httpClient.close();
    LocationService.httpClient = http.Client();
  });

  test('memisahkan desa, kecamatan, kota, dan provinsi DKI Jakarta', () async {
    LocationService.httpClient = MockClient((request) async {
      expect(request.url.path, '/reverse');
      return _json({
        'display_name':
            'Ragunan, Pasar Minggu, Jakarta Selatan, DKI Jakarta, 12550',
        'address': {
          'village': 'Ragunan',
          'suburb': 'Pasar Minggu',
          'city_district': 'Jakarta Selatan',
          'city': 'Daerah Khusus Ibukota Jakarta',
          'postcode': '12550',
        },
      });
    });

    final details = await LocationService().reverseGeocodeDetails(
      -6.294,
      106.82,
    );

    expect(details.village, 'Ragunan');
    expect(details.district, 'Pasar Minggu');
    expect(details.city, 'Jakarta Selatan');
    expect(details.province, 'Daerah Khusus Ibukota Jakarta');
    expect(details.postalCode, '12550');
  });

  test('tidak memakai neighborhood yang berisi alamat gabungan', () async {
    LocationService.httpClient = MockClient((request) async {
      return _json({
        'display_name': 'Tanjungrejo, Sukun, Kota Malang, Jawa Timur, 65147',
        'address': {
          'neighbourhood': '11, Kel Tanjungrejo, Kec Sukun, Kota Malang',
          'suburb': 'Tanjungrejo',
          'district': 'Sukun',
          'city': 'Kota Malang',
          'state': 'Jawa Timur',
          'postcode': '65147',
        },
      });
    });

    final details = await LocationService().reverseGeocodeDetails(
      -7.9897924,
      112.6138542,
    );

    expect(details.village, 'Tanjungrejo');
    expect(details.district, 'Sukun');
    expect(details.city, 'Kota Malang');
    expect(details.province, 'Jawa Timur');
  });
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/widgets.dart' show Locale;
import 'package:geocoding/geocoding.dart' as geocoding;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/administrative_address.dart';

class LocationSuggestion {
  const LocationSuggestion({
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String address;
  final double latitude;
  final double longitude;

  LatLng get point => LatLng(latitude, longitude);
}

enum LocationFailure {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
}

class LocationServiceException implements Exception {
  const LocationServiceException(this.failure);

  final LocationFailure failure;
}

class LocationService {
  static const _requestTimeout = Duration(seconds: 12);
  static const _nominatimInterval = Duration(seconds: 1);
  static const _nominatimUserAgent = 'TaniMart/1.0 (delivery location picker)';
  static const _nominatimBaseUrl = 'https://nominatim.openstreetmap.org';

  static http.Client httpClient = http.Client();
  static Future<void> _nominatimQueue = Future<void>.value();
  static DateTime? _lastNominatimRequest;
  late final geocoding.Geocoding _geocoding = geocoding.Geocoding(
    locale: const Locale('id', 'ID'),
  );

  Future<Position> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationServiceException(LocationFailure.serviceDisabled);
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      throw const LocationServiceException(LocationFailure.permissionDenied);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationServiceException(
        LocationFailure.permissionDeniedForever,
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: _requestTimeout,
      ),
    ).timeout(_requestTimeout);
  }

  Future<List<LocationSuggestion>> searchAddress(String query) async {
    final value = query.trim();
    if (value.length < 3) return const [];

    if (_useOpenStreetMapSearch) return _searchWithOpenStreetMap(value);

    final locations = await _geocoding
        .locationFromAddress(value)
        .timeout(_requestTimeout);
    if (locations.isEmpty) return const [];

    final placemarks = await _geocoding
        .placemarkFromAddress(value)
        .timeout(_requestTimeout);
    return [
      for (var index = 0; index < locations.length && index < 5; index++)
        LocationSuggestion(
          address: index < placemarks.length
              ? _formatPlacemark(placemarks[index], fallback: value)
              : value,
          latitude: locations[index].latitude,
          longitude: locations[index].longitude,
        ),
    ];
  }

  Future<String> reverseGeocode(double latitude, double longitude) async {
    final details = await reverseGeocodeDetails(latitude, longitude);
    return details.address;
  }

  /// Reverse geocoding terstruktur untuk pencocokan destination RajaOngkir.
  Future<AdministrativeAddress> reverseGeocodeDetails(
    double latitude,
    double longitude,
  ) async {
    if (_useOpenStreetMapSearch) {
      return _reverseDetailsWithOpenStreetMap(latitude, longitude);
    }

    final placemarks = await _geocoding
        .placemarkFromCoordinates(latitude, longitude)
        .timeout(_requestTimeout);
    if (placemarks.isEmpty) return const AdministrativeAddress(address: '');
    return _detailsFromPlacemark(placemarks.first);
  }

  bool get _useOpenStreetMapSearch =>
      kIsWeb ||
      (defaultTargetPlatform != TargetPlatform.android &&
          defaultTargetPlatform != TargetPlatform.iOS);

  Future<List<LocationSuggestion>> _searchWithOpenStreetMap(
    String query,
  ) async {
    final uri = Uri.parse('$_nominatimBaseUrl/search').replace(
      queryParameters: {
        'q': query,
        'format': 'jsonv2',
        'addressdetails': '1',
        'limit': '5',
      },
    );
    final response = await _nominatimGet(uri);
    final body = jsonDecode(response.body);
    if (body is! List) {
      throw const FormatException('Hasil pencarian alamat tidak valid.');
    }

    return [
      for (final item in body)
        if (item is Map<String, dynamic>)
          if (_validPoint(item['lat'], item['lon']))
            LocationSuggestion(
              address: item['display_name']?.toString() ?? query,
              latitude: double.parse(item['lat'].toString()),
              longitude: double.parse(item['lon'].toString()),
            ),
    ];
  }

  Future<AdministrativeAddress> _reverseDetailsWithOpenStreetMap(
    double latitude,
    double longitude,
  ) async {
    final uri = Uri.parse('$_nominatimBaseUrl/reverse').replace(
      queryParameters: {
        'lat': latitude.toString(),
        'lon': longitude.toString(),
        'format': 'jsonv2',
        'zoom': '18',
        'addressdetails': '1',
      },
    );
    final response = await _nominatimGet(uri);
    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic>) {
      throw const FormatException('Hasil alamat lokasi tidak valid.');
    }
    return _detailsFromNominatim(body);
  }

  AdministrativeAddress _detailsFromNominatim(Map<String, dynamic> body) {
    final rawAddress = body['address'];
    final addressMap = rawAddress is Map
        ? Map<String, dynamic>.from(rawAddress)
        : const <String, dynamic>{};

    String? pick(List<String> keys) {
      for (final key in keys) {
        final value = addressMap[key]?.toString().trim();
        if (value != null && value.isNotEmpty) return value;
      }
      return null;
    }

    final village = pick([
      'village',
      'suburb',
      'quarter',
      'hamlet',
      'neighbourhood',
    ]);
    final rawCity = pick(['city', 'town', 'county']) ?? pick(['municipality']);
    final province = pick(['state', 'province', 'region']);
    final isProvinceLevel = _isProvinceLevelCity(rawCity);

    // Nominatim Indonesia dapat menaruh nama provinsi (mis. DKI Jakarta) pada
    // field city, kotamadya pada city_district, dan kecamatan pada suburb.
    // Susun ulang menjadi desa/kecamatan/kota/provinsi yang konsisten.
    var city = rawCity;
    if (isProvinceLevel) {
      city = pick(['city_district', 'municipality']) ?? rawCity;
    }

    final excluded = <String>{
      if (rawCity != null) _componentKey(rawCity),
      if (city != null) _componentKey(city),
      if (province != null) _componentKey(province),
    };

    String? pickDistrict(List<String> keys) {
      for (final key in keys) {
        final value = pick([key]);
        if (value == null) continue;
        final valueKey = _componentKey(value);
        if (valueKey.isEmpty || excluded.contains(valueKey)) continue;
        return value;
      }
      return null;
    }

    // DKI Jakarta: `suburb` berisi kecamatan dan `city_district` berisi
    // kotamadya. Di luar DKI, `suburb` umumnya kelurahan sehingga tidak
    // dipakai sebagai kecamatan.
    final district = isProvinceLevel
        ? pickDistrict(['district', 'suburb', 'municipality', 'city_district'])
        : pickDistrict(['district', 'municipality', 'city_district']);
    final resolvedProvince = province ?? (isProvinceLevel ? rawCity : null);

    return _dedupeAdministrative(
      AdministrativeAddress(
        address: body['display_name']?.toString() ?? '',
        village: village,
        district: district,
        city: city,
        province: resolvedProvince,
        postalCode: pick(['postcode']),
      ),
    );
  }

  bool _isProvinceLevelCity(String? value) {
    final key = _componentKey(value);
    return key.contains('daerahkhususibukota') ||
        key == 'dkijakarta' ||
        key == 'jakartaraya' ||
        key == 'jakarta';
  }

  AdministrativeAddress _detailsFromPlacemark(geocoding.Placemark placemark) {
    final city =
        _clean(placemark.locality) ?? _clean(placemark.subAdministrativeArea);
    return _dedupeAdministrative(
      AdministrativeAddress(
        address: _formatPlacemark(placemark),
        village: _clean(placemark.subLocality),
        district: _clean(placemark.subAdministrativeArea),
        city: city,
        province: _clean(placemark.administrativeArea),
        postalCode: _clean(placemark.postalCode),
      ),
    );
  }

  AdministrativeAddress _dedupeAdministrative(AdministrativeAddress value) {
    final city = _clean(value.city);
    final district = _clean(value.district);
    final village = _clean(value.village);
    final cityKey = _componentKey(city);
    final districtKey = _componentKey(district);

    final keptDistrict = districtKey.isNotEmpty && districtKey == cityKey
        ? null
        : district;
    final districtKeyKept = _componentKey(keptDistrict);
    final keptVillage =
        _componentKey(village).isNotEmpty &&
            (_componentKey(village) == cityKey ||
                _componentKey(village) == districtKeyKept)
        ? null
        : village;

    return AdministrativeAddress(
      address: value.address,
      village: keptVillage,
      district: keptDistrict,
      city: city,
      province: _clean(value.province),
      postalCode: _clean(value.postalCode),
    );
  }

  String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  String _componentKey(String? value) =>
      (value ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  Future<http.Response> _nominatimGet(Uri uri) {
    return _serializeNominatimRequest(() async {
      final response = await httpClient
          .get(uri, headers: const {'User-Agent': _nominatimUserAgent})
          .timeout(_requestTimeout);
      if (response.statusCode != 200) {
        throw http.ClientException(
          'Layanan pencarian alamat merespons ${response.statusCode}.',
          uri,
        );
      }
      return response;
    });
  }

  Future<T> _serializeNominatimRequest<T>(Future<T> Function() request) {
    final result = Completer<T>();
    final previous = _nominatimQueue;
    final next = Completer<void>();
    _nominatimQueue = next.future;

    () async {
      await previous;
      try {
        final lastRequest = _lastNominatimRequest;
        if (lastRequest != null) {
          final elapsed = DateTime.now().difference(lastRequest);
          if (elapsed < _nominatimInterval) {
            await Future<void>.delayed(_nominatimInterval - elapsed);
          }
        }
        _lastNominatimRequest = DateTime.now();
        result.complete(await request());
      } catch (error, stackTrace) {
        result.completeError(error, stackTrace);
      } finally {
        next.complete();
      }
    }();

    return result.future;
  }

  bool _validPoint(Object? latitude, Object? longitude) {
    final lat = double.tryParse('$latitude');
    final lon = double.tryParse('$longitude');
    return lat != null &&
        lon != null &&
        lat.isFinite &&
        lon.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lon >= -180 &&
        lon <= 180;
  }

  String _formatPlacemark(
    geocoding.Placemark placemark, {
    String fallback = '',
  }) {
    final components = [
      placemark.street,
      placemark.subLocality,
      placemark.locality,
      placemark.subAdministrativeArea,
      placemark.administrativeArea,
      placemark.postalCode,
      placemark.country,
    ];
    final parts = <String>[];
    for (final component in components) {
      final value = component?.trim();
      if (value != null && value.isNotEmpty && !parts.contains(value)) {
        parts.add(value);
      }
    }
    return parts.isEmpty ? fallback : parts.join(', ');
  }
}

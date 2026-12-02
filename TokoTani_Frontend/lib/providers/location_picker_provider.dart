import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/delivery_location.dart';
import '../services/location_service.dart';

class LocationActionResult {
  const LocationActionResult({this.point, this.message, this.failure});

  final LatLng? point;
  final String? message;
  final LocationFailure? failure;
}

/// State dan logika halaman pemilih lokasi pengiriman.
class LocationPickerProvider extends ChangeNotifier {
  LocationPickerProvider({
    DeliveryLocation? initialLocation,
    String? initialAddress,
    LocationService? locationService,
  }) : _locationService = locationService ?? LocationService() {
    final initial = initialLocation;
    if (initial != null && initial.isValid) {
      _location = initial;
      _query = initial.address;
    } else {
      final address = initialAddress?.trim() ?? '';
      if (address.isNotEmpty) _query = address;
    }
  }

  final LocationService _locationService;

  DeliveryLocation? _location;
  List<LocationSuggestion> _suggestions = const [];
  Timer? _searchDebounce;
  int _reverseRequest = 0;
  int _searchRequest = 0;
  int _locationRequest = 0;
  bool _isSearching = false;
  bool _isLocating = false;
  bool _isResolvingAddress = false;
  bool _isSearchDirty = false;
  bool _mapTileError = false;
  int _mapTileRetry = 0;
  bool _disposed = false;
  String? _searchError;
  String? _locationError;
  String _query = '';
  double _zoom = 15;

  DeliveryLocation? get location => _location;
  List<LocationSuggestion> get suggestions => _suggestions;
  bool get isSearching => _isSearching;
  bool get isLocating => _isLocating;
  bool get isResolvingAddress => _isResolvingAddress;
  bool get isSearchDirty => _isSearchDirty;
  bool get mapTileError => _mapTileError;
  int get mapTileRetry => _mapTileRetry;
  String? get searchError => _searchError;
  String? get locationError => _locationError;
  String get query => _query;
  double get zoom => _zoom;
  bool get canConfirm =>
      _location?.isValid == true &&
      !_isResolvingAddress &&
      !_isSearchDirty &&
      !_isSearching;

  void start() {
    if (_location == null && _query.trim().length >= 3) {
      onQueryChanged(_query);
    }
  }

  void onQueryChanged(String query) {
    _searchDebounce?.cancel();
    _locationRequest++;
    final requestId = ++_searchRequest;
    _reverseRequest++;
    _query = query.trim();

    if (_query.length < 3) {
      _suggestions = const [];
      _searchError = null;
      _isSearching = false;
      _isSearchDirty = _query.isNotEmpty;
      _isResolvingAddress = false;
      if (_query.isEmpty) _isLocating = false;
      _notify();
      return;
    }

    _isSearching = true;
    _searchError = null;
    _isSearchDirty = true;
    _isLocating = false;
    _isResolvingAddress = false;
    _notify();
    _searchDebounce = Timer(
      const Duration(milliseconds: 1100),
      () => _searchAddress(_query, requestId),
    );
  }

  Future<void> _searchAddress(String query, int requestId) async {
    try {
      final results = await _locationService.searchAddress(query);
      if (_disposed || requestId != _searchRequest || query != _query) {
        return;
      }
      _suggestions = results;
      _isSearching = false;
      _searchError = results.isEmpty
          ? 'Alamat tidak ditemukan. Coba kata kunci lain.'
          : null;
      _notify();
    } on TimeoutException {
      if (_disposed || requestId != _searchRequest) return;
      _isSearching = false;
      _searchError = 'Pencarian alamat melewati batas waktu.';
      _notify();
    } catch (_) {
      if (_disposed || requestId != _searchRequest) return;
      _isSearching = false;
      _searchError = 'Alamat belum dapat dicari. Periksa koneksi internet.';
      _notify();
    }
  }

  LatLng chooseSuggestion(LocationSuggestion suggestion) {
    _reverseRequest++;
    _suggestions = const [];
    _isSearchDirty = false;
    _query = suggestion.address;
    _location = DeliveryLocation(
      address: suggestion.address,
      latitude: suggestion.latitude,
      longitude: suggestion.longitude,
    );
    _locationError = null;
    _notify();
    return suggestion.point;
  }

  Future<LocationActionResult> useCurrentLocation() async {
    if (_isLocating) return const LocationActionResult();
    final requestId = ++_locationRequest;
    _isLocating = true;
    _locationError = null;
    _isSearchDirty = false;
    _notify();

    try {
      final position = await _locationService.currentPosition();
      if (_disposed || requestId != _locationRequest) {
        return const LocationActionResult();
      }
      final point = LatLng(position.latitude, position.longitude);
      _location = DeliveryLocation(
        address: _fallbackAddress(point),
        latitude: point.latitude,
        longitude: point.longitude,
        accuracy: position.accuracy,
      );
      _isLocating = false;
      _isResolvingAddress = true;
      _notify();
      unawaited(resolveAddress(point));
      return LocationActionResult(point: point);
    } on LocationServiceException catch (error) {
      if (_disposed || requestId != _locationRequest) {
        return const LocationActionResult();
      }
      final message = switch (error.failure) {
        LocationFailure.serviceDisabled =>
          'GPS tidak aktif. Aktifkan layanan lokasi atau cari alamat.',
        LocationFailure.permissionDenied =>
          'Izin lokasi ditolak. Anda tetap dapat mencari atau memilih lokasi di peta.',
        LocationFailure.permissionDeniedForever =>
          kIsWeb
              ? 'Izin lokasi ditolak. Aktifkan izin lokasi untuk situs ini di pengaturan browser.'
              : 'Izin lokasi ditolak permanen. Aktifkan izin dari pengaturan perangkat.',
      };
      _isLocating = false;
      _locationError = message;
      _notify();
      return LocationActionResult(message: message, failure: error.failure);
    } on TimeoutException {
      if (_disposed || requestId != _locationRequest) {
        return const LocationActionResult();
      }
      const message =
          'Lokasi GPS belum ditemukan. Coba lagi atau pilih manual di peta.';
      _isLocating = false;
      _locationError = message;
      _notify();
      return const LocationActionResult(message: message);
    } catch (_) {
      if (_disposed || requestId != _locationRequest) {
        return const LocationActionResult();
      }
      const message =
          'Lokasi GPS belum dapat diambil. Anda tetap dapat memilih manual.';
      _isLocating = false;
      _locationError = message;
      _notify();
      return const LocationActionResult(message: message);
    }
  }

  void onMapMoved(LatLng center, double zoom) {
    if (_zoom != zoom) {
      _zoom = zoom.clamp(3.0, 19.0).toDouble();
      _notify();
    }
    updateCenter(center);
  }

  void updateCenter(LatLng center) {
    _locationRequest++;
    final point = LatLng(center.latitude, center.longitude);
    final previous = _location;
    if (previous != null &&
        (previous.latitude - point.latitude).abs() < 0.0000001 &&
        (previous.longitude - point.longitude).abs() < 0.0000001) {
      return;
    }
    _location = DeliveryLocation(
      address: _fallbackAddress(point),
      latitude: point.latitude,
      longitude: point.longitude,
    );
    _locationError = null;
    _isResolvingAddress = true;
    _isSearchDirty = false;
    _notify();
    unawaited(resolveAddress(point));
  }

  Future<void> resolveAddress(LatLng point) async {
    final requestId = ++_reverseRequest;
    try {
      final address = await _locationService.reverseGeocode(
        point.latitude,
        point.longitude,
      );
      if (_disposed || requestId != _reverseRequest) return;
      final current = _location;
      if (current == null) return;
      _location = DeliveryLocation(
        address: address.trim().isEmpty ? _fallbackAddress(point) : address,
        latitude: point.latitude,
        longitude: point.longitude,
        accuracy: current.accuracy,
      );
      _query = _location!.address;
      _isResolvingAddress = false;
      _isSearchDirty = false;
      _notify();
    } catch (_) {
      if (_disposed || requestId != _reverseRequest) return;
      _isResolvingAddress = false;
      _locationError =
          'Alamat otomatis tidak tersedia. Koordinat lokasi tetap dapat digunakan.';
      _notify();
    }
  }

  double zoomBy(double amount) {
    _zoom = (_zoom + amount).clamp(3.0, 19.0).toDouble();
    _notify();
    return _zoom;
  }

  void markMapTileError() {
    if (_mapTileError) return;
    _mapTileError = true;
    _notify();
  }

  void retryMapTiles() {
    _mapTileError = false;
    _mapTileRetry++;
    _notify();
  }

  DeliveryLocation? confirmLocation() {
    final location = _location;
    if (location == null || !location.isValid) {
      _locationError = 'Pilih lokasi yang valid terlebih dahulu.';
      _notify();
      return null;
    }
    return location;
  }

  String _fallbackAddress(LatLng point) =>
      'Lokasi terpilih (${point.latitude.toStringAsFixed(6)}, '
      '${point.longitude.toStringAsFixed(6)})';

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _searchDebounce?.cancel();
    super.dispose();
  }
}

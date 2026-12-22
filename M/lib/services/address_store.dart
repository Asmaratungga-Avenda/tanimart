import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';

/// Alamat pelanggan yang disimpan di perangkat dan dibackend untuk mempertahankan sesi.
class SavedAddress {
  const SavedAddress({
    required this.name,
    required this.address,
    this.latitude,
    this.longitude,
    this.accuracy,
    this.village,
    this.district,
    this.city,
    this.province,
    this.postalCode,
    this.destinationId,
    this.destinationLabel,
  });

  final String name;
  final String address;
  final double? latitude;
  final double? longitude;
  final double? accuracy;
  final String? village;
  final String? district;
  final String? city;
  final String? province;
  final String? postalCode;
  final int? destinationId;
  final String? destinationLabel;
}

class AddressStore {
  const AddressStore._();

  static String _key(int? userId, String field) =>
      'checkout_${field}_${userId ?? 0}';

  static Future<SavedAddress?> load(int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_key(userId, 'name'));
      final address = prefs.getString(_key(userId, 'address'));
      if (address == null || address.trim().isEmpty) return null;
      return SavedAddress(
        name: name ?? '',
        address: address,
        latitude: prefs.getDouble(_key(userId, 'latitude')),
        longitude: prefs.getDouble(_key(userId, 'longitude')),
        accuracy: prefs.getDouble(_key(userId, 'accuracy')),
        village: prefs.getString(_key(userId, 'village')),
        district: prefs.getString(_key(userId, 'district')),
        city: prefs.getString(_key(userId, 'city')),
        province: prefs.getString(_key(userId, 'province')),
        postalCode: prefs.getString(_key(userId, 'postal_code')),
        destinationId: prefs.getInt(_key(userId, 'destination_id')),
        destinationLabel: prefs.getString(_key(userId, 'destination_label')),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> _saveOptional(
    SharedPreferences prefs,
    String key,
    String? value,
  ) async {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(key);
    } else {
      await prefs.setString(key, trimmed);
    }
  }

  static Future<void> save(int? userId, SavedAddress value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(userId, 'name'), value.name);
      await prefs.setString(_key(userId, 'address'), value.address);
      if (value.latitude != null) {
        await prefs.setDouble(_key(userId, 'latitude'), value.latitude!);
      } else {
        await prefs.remove(_key(userId, 'latitude'));
      }
      if (value.longitude != null) {
        await prefs.setDouble(_key(userId, 'longitude'), value.longitude!);
      } else {
        await prefs.remove(_key(userId, 'longitude'));
      }
      if (value.accuracy != null) {
        await prefs.setDouble(_key(userId, 'accuracy'), value.accuracy!);
      } else {
        await prefs.remove(_key(userId, 'accuracy'));
      }
      await _saveOptional(prefs, _key(userId, 'village'), value.village);
      await _saveOptional(prefs, _key(userId, 'district'), value.district);
      await _saveOptional(prefs, _key(userId, 'city'), value.city);
      await _saveOptional(prefs, _key(userId, 'province'), value.province);
      await _saveOptional(prefs, _key(userId, 'postal_code'), value.postalCode);
      if (value.destinationId != null && value.destinationId! > 0) {
        await prefs.setInt(_key(userId, 'destination_id'), value.destinationId!);
      } else {
        await prefs.remove(_key(userId, 'destination_id'));
      }
      await _saveOptional(
        prefs,
        _key(userId, 'destination_label'),
        value.destinationLabel,
      );

      await _syncToBackend(userId, value);
    } catch (_) {
      // Gagal menyimpan alamat tidak boleh menghalangi pesanan.
    }
  }

  static Future<void> _syncToBackend(int? userId, SavedAddress value) async {
    final token = await ApiService.readAuthToken();
    if (userId == null || token == null || token.isEmpty) return;
    if (value.latitude == null || value.longitude == null) return;
    try {
      await ApiService.createAddress(
        label: value.name,
        alamat: value.address,
        latitude: value.latitude!,
        longitude: value.longitude!,
        village: value.village,
        district: value.district,
        city: value.city,
        province: value.province,
        postalCode: value.postalCode,
        destinationId: value.destinationId,
        destinationLabel: value.destinationLabel,
      );
    } catch (_) {
      // Gagal sinkronisasi ke backend tidak menghalangi penggunaan lokal.
    }
  }
}

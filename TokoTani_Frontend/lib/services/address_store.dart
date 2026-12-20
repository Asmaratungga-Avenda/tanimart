import 'package:shared_preferences/shared_preferences.dart';

/// Alamat pelanggan untuk pengiriman. Dipakai sebagai data buku alamat dari
/// server sekaligus cache lokal alamat default agar checkout tetap terisi
/// meskipun sedang offline.
class SavedAddress {
  const SavedAddress({
    this.id,
    this.label,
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
    this.isDefault = false,
  });

  final int? id;
  final String? label;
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
  final bool isDefault;

  factory SavedAddress.fromJson(Map<String, dynamic> json) {
    double? toDouble(dynamic value) => value == null
        ? null
        : double.tryParse('$value');

    return SavedAddress(
      id: int.tryParse('${json['id'] ?? ''}'),
      label: (json['label'] ?? '').toString().trim().isEmpty
          ? null
          : '${json['label']}'.trim(),
      name: '${json['nama_penerima'] ?? json['name'] ?? ''}'.trim(),
      address: '${json['alamat'] ?? json['address'] ?? ''}'.trim(),
      latitude: toDouble(json['latitude']),
      longitude: toDouble(json['longitude']),
      accuracy: toDouble(json['accuracy']),
      village: json['village']?.toString(),
      district: json['district']?.toString(),
      city: json['city']?.toString(),
      province: json['province']?.toString(),
      postalCode: (json['postal_code'] ?? json['postalCode'])?.toString(),
      isDefault:
          json['is_default'] == true ||
          json['is_default'] == 1 ||
          '${json['is_default']}'.toLowerCase() == 'true' ||
          '${json['is_default']}' == '1',
    );
  }

  Map<String, dynamic> toApiPayload({bool? isDefault}) => {
    'label': (label ?? '').trim().isEmpty ? null : label!.trim(),
    'nama_penerima': name.trim(),
    'alamat': address.trim(),
    'latitude': latitude,
    'longitude': longitude,
    'accuracy': accuracy,
    'village': _clean(village),
    'district': _clean(district),
    'city': _clean(city),
    'province': _clean(province),
    'postal_code': _clean(postalCode),
    'is_default': isDefault ?? this.isDefault,
  };

  SavedAddress copyWith({
    int? id,
    String? label,
    String? name,
    String? address,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? village,
    String? district,
    String? city,
    String? province,
    String? postalCode,
    bool? isDefault,
  }) {
    return SavedAddress(
      id: id ?? this.id,
      label: label ?? this.label,
      name: name ?? this.name,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      accuracy: accuracy ?? this.accuracy,
      village: village ?? this.village,
      district: district ?? this.district,
      city: city ?? this.city,
      province: province ?? this.province,
      postalCode: postalCode ?? this.postalCode,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  static String? _clean(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}

class AddressStore {
  const AddressStore._();

  static const List<String> _fields = [
    'name',
    'address',
    'latitude',
    'longitude',
    'accuracy',
    'village',
    'district',
    'city',
    'province',
    'postal_code',
    'id',
    'label',
    'is_default',
  ];

  static String _key(int? userId, String field) =>
      'checkout_${field}_${userId ?? 0}';

  static Future<SavedAddress?> load(int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_key(userId, 'name'));
      final address = prefs.getString(_key(userId, 'address'));
      if (address == null || address.trim().isEmpty) return null;
      return SavedAddress(
        id: prefs.getInt(_key(userId, 'id')),
        label: prefs.getString(_key(userId, 'label')),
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
        isDefault: prefs.getBool(_key(userId, 'is_default')) ?? false,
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
      if (value.id != null) {
        await prefs.setInt(_key(userId, 'id'), value.id!);
      } else {
        await prefs.remove(_key(userId, 'id'));
      }
      await _saveOptional(prefs, _key(userId, 'label'), value.label);
      await prefs.setBool(_key(userId, 'is_default'), value.isDefault);
      await _saveOptional(prefs, _key(userId, 'village'), value.village);
      await _saveOptional(prefs, _key(userId, 'district'), value.district);
      await _saveOptional(prefs, _key(userId, 'city'), value.city);
      await _saveOptional(prefs, _key(userId, 'province'), value.province);
      await _saveOptional(prefs, _key(userId, 'postal_code'), value.postalCode);
    } catch (_) {
      // Gagal menyimpan alamat tidak boleh menghalangi pesanan.
    }
  }

  /// Menyimpan alamat hasil checkout hanya bila pelanggan belum memiliki
  /// alamat default, agar alamat utama dari halaman Akun tidak tertimpa.
  static Future<void> saveIfAbsent(int? userId, SavedAddress value) async {
    final existing = await load(userId);
    if (existing != null) return;
    await save(userId, value);
  }

  static Future<void> clear(int? userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final field in _fields) {
        await prefs.remove(_key(userId, field));
      }
    } catch (_) {
      // Abaikan kegagalan pembersihan cache lokal.
    }
  }
}

/// Komponen alamat administratif hasil reverse geocoding.
///
/// Field dapat kosong tergantung provider geocoding; pencocokan tujuan
/// membutuhkan minimal [city]. Komponen lain dipakai sebagai validasi tambahan.
class AdministrativeAddress {
  const AdministrativeAddress({
    required this.address,
    this.village,
    this.district,
    this.city,
    this.province,
    this.postalCode,
  });

  final String address;
  final String? village;
  final String? district;
  final String? city;
  final String? province;
  final String? postalCode;

  bool get hasCity => (city ?? '').trim().isNotEmpty;

  bool get canResolve => address.trim().isNotEmpty && hasCity;

  Map<String, dynamic> toApiJson() {
    final payload = <String, dynamic>{'address': address.trim()};
    void put(String key, String? value) {
      final trimmed = value?.trim() ?? '';
      if (trimmed.isNotEmpty) payload[key] = trimmed;
    }

    put('village', village);
    put('district', district);
    put('city', city);
    put('province', province);
    put('postal_code', postalCode);
    return payload;
  }
}

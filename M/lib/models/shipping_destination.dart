class ShippingDestination {
  const ShippingDestination({
    required this.id,
    required this.label,
    this.provinceName,
    this.cityName,
    this.districtName,
    this.subdistrictName,
    this.zipCode,
  });

  final int id;
  final String label;
  final String? provinceName;
  final String? cityName;
  final String? districtName;
  final String? subdistrictName;
  final String? zipCode;

  factory ShippingDestination.fromJson(Map<String, dynamic> json) {
    return ShippingDestination(
      id: int.tryParse('${json['id']}') ?? 0,
      label: '${json['label'] ?? ''}'.trim(),
      provinceName: json['province_name']?.toString(),
      cityName: json['city_name']?.toString(),
      districtName: json['district_name']?.toString(),
      subdistrictName: json['subdistrict_name']?.toString(),
      zipCode: json['zip_code']?.toString(),
    );
  }

  String get subtitle {
    final parts = <String>[
      if (districtName != null && districtName!.trim().isNotEmpty)
        districtName!,
      if (cityName != null && cityName!.trim().isNotEmpty) cityName!,
      if (provinceName != null && provinceName!.trim().isNotEmpty)
        provinceName!,
    ];
    return parts.join(', ');
  }
}

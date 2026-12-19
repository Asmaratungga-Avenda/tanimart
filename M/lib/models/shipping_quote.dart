import 'courier.dart';

class ShippingQuote {
  const ShippingQuote({
    required this.courierCode,
    required this.courierName,
    required this.service,
    required this.cost,
    this.description,
    this.etd,
  });

  final String courierCode;
  final String courierName;
  final String service;
  final int cost;
  final String? description;
  final String? etd;

  String get label => '$courierName · $service';

  factory ShippingQuote.fromJson(Map<String, dynamic> json) {
    return ShippingQuote(
      courierCode: '${json['courier_code'] ?? ''}'.trim().toLowerCase(),
      courierName: '${json['courier_name'] ?? ''}'.trim(),
      service: '${json['service'] ?? ''}'.trim(),
      cost: int.tryParse('${json['cost'] ?? 0}') ?? 0,
      description: json['description']?.toString(),
      etd: json['etd']?.toString(),
    );
  }
}

class ShippingQuoteResult {
  const ShippingQuoteResult({required this.weightGram, required this.services});

  final int weightGram;
  final List<ShippingQuote> services;
}

class ShippingStatus {
  const ShippingStatus({required this.configured, required this.couriers});

  final bool configured;
  final List<Courier> couriers;

  static const empty = ShippingStatus(configured: false, couriers: []);
}

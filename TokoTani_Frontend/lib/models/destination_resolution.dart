import 'shipping_destination.dart';

enum DestinationMatchStatus { matched, notFound, ambiguous, incomplete, failed }

/// Hasil pencocokan otomatis alamat administratif ke destination RajaOngkir.
class DestinationResolution {
  const DestinationResolution({
    required this.status,
    required this.message,
    this.destination,
    this.suggestions = const [],
  });

  final DestinationMatchStatus status;
  final String message;
  final ShippingDestination? destination;
  final List<ShippingDestination> suggestions;

  bool get isMatched =>
      status == DestinationMatchStatus.matched && destination != null;

  factory DestinationResolution.fromJson(Map<String, dynamic> json) {
    final rawDestination = json['destination'];
    final destination = rawDestination is Map
        ? ShippingDestination.fromJson(
            Map<String, dynamic>.from(rawDestination),
          )
        : null;
    final matched =
        json['matched'] == true && destination != null && destination.id > 0;
    final reason = '${json['reason'] ?? ''}';
    final status = matched
        ? DestinationMatchStatus.matched
        : switch (reason) {
            'ambiguous' => DestinationMatchStatus.ambiguous,
            'incomplete_address' => DestinationMatchStatus.incomplete,
            _ => DestinationMatchStatus.notFound,
          };

    final rawSuggestions = json['suggestions'];
    final suggestions = rawSuggestions is List
        ? rawSuggestions
              .whereType<Map>()
              .map(
                (item) => ShippingDestination.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .where((item) => item.id > 0)
              .toList()
        : const <ShippingDestination>[];

    return DestinationResolution(
      status: status,
      destination: matched ? destination : null,
      suggestions: suggestions,
      message: '${json['message'] ?? ''}'.trim(),
    );
  }

  static const failed = DestinationResolution(
    status: DestinationMatchStatus.failed,
    message:
        'Tujuan pengiriman belum dapat dicocokkan otomatis. '
        'Pilih tujuan secara manual.',
  );
}

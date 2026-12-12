import 'delivery_location.dart';
import 'destination_resolution.dart';
import 'shipping_destination.dart';

/// Hasil pemilihan lokasi dari peta Leaflet.
///
/// [destination] hanya terisi jika pencocokan otomatis berhasil. Jika null,
/// checkout tetap menyediakan pencarian tujuan manual sebagai fallback.
class LocationSelection {
  const LocationSelection({
    required this.location,
    this.destination,
    this.matchStatus,
    this.matchMessage,
  });

  final DeliveryLocation location;
  final ShippingDestination? destination;
  final DestinationMatchStatus? matchStatus;
  final String? matchMessage;

  bool get hasMatchedDestination => destination != null;
}

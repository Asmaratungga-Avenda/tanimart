import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:tokotani/models/delivery_tracking.dart';

void main() {
  test('parses tracking snapshot fields and numeric strings', () {
    final tracking = DeliveryTrackingModel.fromJson({
      'order_id': 17,
      'status': 'DIKIRIM',
      'origin': {
        'label': 'Gudang TaniMart',
        'latitude': '-7.98',
        'longitude': 112.61,
      },
      'destination': {
        'label': 'Alamat pelanggan',
        'latitude': -7.99,
        'longitude': '112.62',
      },
      'current_position': {'latitude': -7.985, 'longitude': 112.615},
      'progress_percentage': '37.5',
      'estimated_remaining_seconds': 12,
      'started_at': '2026-12-22T10:00:00+07:00',
      'estimated_arrival_at': '2026-12-22T10:00:12+07:00',
      'is_simulation': true,
    });

    expect(tracking.orderId, 17);
    expect(tracking.status, 'dikirim');
    expect(tracking.origin?.latLng, const LatLng(-7.98, 112.61));
    expect(tracking.destination?.label, 'Alamat pelanggan');
    expect(tracking.currentPosition?.latLng, const LatLng(-7.985, 112.615));
    expect(tracking.progressPercentage, 37.5);
    expect(tracking.estimatedRemainingSeconds, 12);
    expect(tracking.startedAt, isNotNull);
    expect(tracking.estimatedArrivalAt, isNotNull);
    expect(tracking.isSimulation, isTrue);
  });

  test('keeps missing and invalid coordinates nullable', () {
    final tracking = DeliveryTrackingModel.fromJson({
      'order_id': '17',
      'status': 'dikirim',
      'origin': {'latitude': -91, 'longitude': 112},
      'destination': {'latitude': -7.9, 'longitude': 'not-a-coordinate'},
      'current_position': null,
      'progress_percentage': 101,
      'estimated_remaining_seconds': -1,
      'started_at': 'invalid-date',
    });

    expect(tracking.orderId, 17);
    expect(tracking.origin?.latLng, isNull);
    expect(tracking.destination?.latLng, isNull);
    expect(tracking.currentPosition, isNull);
    expect(tracking.progressPercentage, isNull);
    expect(tracking.estimatedRemainingSeconds, isNull);
    expect(tracking.startedAt, isNull);
    expect(tracking.isSimulation, isFalse);
  });
}

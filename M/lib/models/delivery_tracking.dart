import 'package:latlong2/latlong.dart';

class DeliveryTrackingPoint {
  const DeliveryTrackingPoint({this.label, this.latitude, this.longitude});

  final String? label;
  final double? latitude;
  final double? longitude;

  LatLng? get latLng {
    final lat = latitude;
    final lon = longitude;
    if (lat == null || lon == null) return null;
    return LatLng(lat, lon);
  }

  factory DeliveryTrackingPoint.fromJson(dynamic json) {
    if (json is! Map) return const DeliveryTrackingPoint();
    final data = Map<String, dynamic>.from(json);
    return DeliveryTrackingPoint(
      label: _stringValue(data['label']),
      latitude: _coordinate(data['latitude'], min: -90, max: 90),
      longitude: _coordinate(data['longitude'], min: -180, max: 180),
    );
  }
}

class DeliveryTrackingModel {
  const DeliveryTrackingModel({
    this.orderId,
    this.status = '',
    this.origin,
    this.destination,
    this.currentPosition,
    this.progressPercentage,
    this.estimatedRemainingSeconds,
    this.startedAt,
    this.estimatedArrivalAt,
    this.isSimulation = false,
  });

  final int? orderId;
  final String status;
  final DeliveryTrackingPoint? origin;
  final DeliveryTrackingPoint? destination;
  final DeliveryTrackingPoint? currentPosition;
  final double? progressPercentage;
  final int? estimatedRemainingSeconds;
  final DateTime? startedAt;
  final DateTime? estimatedArrivalAt;
  final bool isSimulation;

  factory DeliveryTrackingModel.fromJson(Map<String, dynamic> json) {
    return DeliveryTrackingModel(
      orderId: _integerValue(json['order_id']),
      status: _stringValue(json['status'])?.toLowerCase() ?? '',
      origin: json['origin'] == null
          ? null
          : DeliveryTrackingPoint.fromJson(json['origin']),
      destination: json['destination'] == null
          ? null
          : DeliveryTrackingPoint.fromJson(json['destination']),
      currentPosition: json['current_position'] == null
          ? null
          : DeliveryTrackingPoint.fromJson(json['current_position']),
      progressPercentage: _percentage(json['progress_percentage']),
      estimatedRemainingSeconds: _nonNegativeInteger(
        json['estimated_remaining_seconds'],
      ),
      startedAt: _dateTime(json['started_at']),
      estimatedArrivalAt: _dateTime(json['estimated_arrival_at']),
      isSimulation: _booleanValue(json['is_simulation']),
    );
  }
}

double? _coordinate(dynamic value, {required double min, required double max}) {
  final coordinate = _numberValue(value);
  if (coordinate == null || coordinate < min || coordinate > max) return null;
  return coordinate;
}

double? _percentage(dynamic value) {
  final percentage = _numberValue(value);
  if (percentage == null || percentage < 0 || percentage > 100) return null;
  return percentage;
}

double? _numberValue(dynamic value) {
  if (value is num) {
    final number = value.toDouble();
    return number.isFinite ? number : null;
  }
  if (value is String) {
    final number = double.tryParse(value);
    return number != null && number.isFinite ? number : null;
  }
  return null;
}

int? _integerValue(dynamic value) {
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  if (value is String) return int.tryParse(value);
  return null;
}

int? _nonNegativeInteger(dynamic value) {
  final integer = _integerValue(value);
  return integer != null && integer >= 0 ? integer : null;
}

DateTime? _dateTime(dynamic value) {
  if (value is! String || value.isEmpty) return null;
  return DateTime.tryParse(value);
}

String? _stringValue(dynamic value) {
  if (value is! String || value.trim().isEmpty) return null;
  return value.trim();
}

bool _booleanValue(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value == 1;
  if (value is String) return value.toLowerCase() == 'true';
  return false;
}

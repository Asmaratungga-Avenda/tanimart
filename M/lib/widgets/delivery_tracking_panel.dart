import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/order_status.dart';
import '../models/delivery_tracking.dart';
import '../services/api_service.dart';
import 'app/app_card.dart';
import 'status/inline_banner.dart';
import 'status/status_badge.dart';

class DeliveryTrackingPanel extends StatefulWidget {
  const DeliveryTrackingPanel({
    super.key,
    required this.orderId,
    required this.orderStatus,
    this.onOrderStatusChanged,
  });

  static const Duration pollInterval = Duration(seconds: 5);

  static bool shouldShowForOrderStatus(String status) => const {
    OrderStatus.shipping,
    OrderStatus.arrived,
    OrderStatus.completed,
  }.contains(OrderStatus.normalize(status));

  final int orderId;
  final String orderStatus;
  final ValueChanged<String>? onOrderStatusChanged;

  @override
  State<DeliveryTrackingPanel> createState() => _DeliveryTrackingPanelState();
}

class _DeliveryTrackingPanelState extends State<DeliveryTrackingPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _markerAnimation;
  Timer? _pollingTimer;
  DeliveryTrackingModel? _tracking;
  LatLng? _markerPosition;
  LatLng? _markerStart;
  LatLng? _markerTarget;
  String? _error;
  bool _loading = true;
  bool _requestInFlight = false;
  bool _reloadAfterRequest = false;

  @override
  void initState() {
    super.initState();
    _markerAnimation = AnimationController(
      vsync: this,
      duration: DeliveryTrackingPanel.pollInterval,
    )..addListener(_updateMarkerAnimation);
    unawaited(_loadTracking());
  }

  @override
  void didUpdateWidget(covariant DeliveryTrackingPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId) {
      _stopPolling();
      _tracking = null;
      _markerPosition = null;
      _markerStart = null;
      _markerTarget = null;
      _error = null;
      _loading = true;
      unawaited(_loadTracking());
      return;
    }

    if (oldWidget.orderStatus != widget.orderStatus) {
      _syncPolling(_tracking);
      final orderStatus = OrderStatus.normalize(widget.orderStatus);
      if (orderStatus == OrderStatus.arrived ||
          orderStatus == OrderStatus.completed) {
        _markerAnimation.stop();
        _markerStart = null;
        _markerTarget = null;
        _markerPosition = _tracking?.destination?.latLng ?? _markerPosition;
      }
      if (_tracking?.status != orderStatus) {
        if (_requestInFlight) {
          _reloadAfterRequest = true;
        } else {
          unawaited(_loadTracking());
        }
      }
    }
  }

  @override
  void dispose() {
    _stopPolling();
    _markerAnimation
      ..removeListener(_updateMarkerAnimation)
      ..dispose();
    super.dispose();
  }

  Future<void> _loadTracking() async {
    if (_requestInFlight || !mounted) return;
    _requestInFlight = true;
    if (_tracking == null) setState(() => _loading = true);

    try {
      final snapshot = await ApiService.getDeliveryTracking(widget.orderId);
      if (!mounted) return;
      _applySnapshotToMarker(snapshot);
      setState(() {
        _tracking = snapshot;
        _error = null;
        _loading = false;
      });
      _syncPolling(snapshot);
      final status = OrderStatus.normalize(snapshot.status);
      if ((status == OrderStatus.arrived || status == OrderStatus.completed) &&
          status != OrderStatus.normalize(widget.orderStatus)) {
        widget.onOrderStatusChanged?.call(status);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
      _syncPolling(_tracking);
    } finally {
      _requestInFlight = false;
      if (mounted && _reloadAfterRequest) {
        _reloadAfterRequest = false;
        unawaited(_loadTracking());
      }
    }
  }

  void _applySnapshotToMarker(DeliveryTrackingModel snapshot) {
    final status = OrderStatus.normalize(snapshot.status);
    final isTerminal =
        status == OrderStatus.arrived || status == OrderStatus.completed;
    final target = isTerminal
        ? snapshot.destination?.latLng ?? snapshot.currentPosition?.latLng
        : snapshot.currentPosition?.latLng;
    if (target == null) return;

    final current = _markerPosition;
    if (current == null || isTerminal || status != OrderStatus.shipping) {
      _markerAnimation.stop();
      _markerStart = null;
      _markerTarget = null;
      _markerPosition = target;
      return;
    }
    if (current.latitude == target.latitude &&
        current.longitude == target.longitude) {
      return;
    }

    _markerStart = current;
    _markerTarget = target;
    _markerAnimation
      ..duration = DeliveryTrackingPanel.pollInterval
      ..forward(from: 0);
  }

  void _updateMarkerAnimation() {
    final start = _markerStart;
    final target = _markerTarget;
    if (!mounted || start == null || target == null) return;
    final progress = _markerAnimation.value;
    setState(() {
      _markerPosition = LatLng(
        start.latitude + (target.latitude - start.latitude) * progress,
        start.longitude + (target.longitude - start.longitude) * progress,
      );
    });
  }

  void _syncPolling(DeliveryTrackingModel? snapshot) {
    final snapshotStatus = snapshot == null
        ? null
        : OrderStatus.normalize(snapshot.status);
    final shouldPoll =
        OrderStatus.normalize(widget.orderStatus) == OrderStatus.shipping &&
        (snapshotStatus == null || snapshotStatus == OrderStatus.shipping);
    if (shouldPoll) {
      _pollingTimer ??= Timer.periodic(
        DeliveryTrackingPanel.pollInterval,
        (_) => unawaited(_loadTracking()),
      );
    } else {
      _stopPolling();
    }
  }

  void _stopPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tracking = _tracking;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                ),
                child: Icon(
                  Icons.local_shipping_rounded,
                  size: AppIconSize.md,
                  color: p.brandText,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tracking?.isSimulation == false
                          ? 'Informasi Pengiriman'
                          : 'Simulasi Pengiriman',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Posisi simulasi, bukan GPS kurir',
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              if (tracking != null) StatusBadge.order(tracking.status),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.md),
            InlineBanner(
              message: _error!,
              icon: Icons.cloud_off_outlined,
              actionLabel: 'Coba lagi',
              onAction: () => unawaited(_loadTracking()),
            ),
          ],
          if (tracking == null) ...[
            const SizedBox(height: AppSpacing.lg),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.md),
                  child: CircularProgressIndicator(),
                ),
              ),
          ] else ...[
            const SizedBox(height: AppSpacing.lg),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 520;
                final info = _buildInformation(context, tracking);
                final map = _buildMapSection(context, tracking);
                if (!isWide) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      info,
                      const SizedBox(height: AppSpacing.lg),
                      map,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 2, child: info),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 3, child: map),
                  ],
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInformation(
    BuildContext context,
    DeliveryTrackingModel tracking,
  ) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final progress = tracking.progressPercentage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Progres perjalanan', style: text.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        LinearProgressIndicator(
          value: progress == null ? null : progress / 100,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          progress == null
              ? 'Progres belum tersedia'
              : '${progress.toStringAsFixed(1)}%',
          style: text.bodySmall?.copyWith(
            color: p.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _locationLabel(
          context,
          icon: Icons.trip_origin_rounded,
          title: 'Asal',
          point: tracking.origin,
        ),
        const SizedBox(height: AppSpacing.sm),
        _locationLabel(
          context,
          icon: Icons.location_on_rounded,
          title: 'Tujuan',
          point: tracking.destination,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Estimasi',
          style: text.bodySmall?.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          _remainingTimeLabel(tracking),
          style: text.titleSmall?.copyWith(color: p.brandText),
        ),
      ],
    );
  }

  Widget _locationLabel(
    BuildContext context, {
    required IconData icon,
    required String title,
    required DeliveryTrackingPoint? point,
  }) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final coordinates = point?.latLng;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: p.brandText),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.bodySmall?.copyWith(color: p.textSecondary),
              ),
              Text(
                point?.label ?? 'Koordinat tidak tersedia',
                style: text.bodyMedium,
              ),
              if (coordinates != null)
                Text(
                  '${coordinates.latitude.toStringAsFixed(5)}, '
                  '${coordinates.longitude.toStringAsFixed(5)}',
                  style: text.bodySmall?.copyWith(color: p.textSecondary),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMapSection(
    BuildContext context,
    DeliveryTrackingModel tracking,
  ) {
    final p = context.palette;
    final origin = tracking.origin?.latLng;
    final destination = tracking.destination?.latLng;
    if (origin == null || destination == null) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: p.sunken,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Text(
          'Peta belum tersedia karena koordinat asal atau tujuan tidak lengkap.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }

    final current = _markerPosition ?? tracking.currentPosition?.latLng;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: SizedBox(
            height: 260,
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCameraFit: CameraFit.bounds(
                      bounds: LatLngBounds.fromPoints([origin, destination]),
                      padding: const EdgeInsets.all(40),
                      maxZoom: 16,
                    ),
                    minZoom: 3,
                    maxZoom: 19,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.tokotani',
                      maxNativeZoom: 19,
                    ),
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: [origin, destination],
                          color: p.brandText.withValues(alpha: 0.75),
                          strokeWidth: 4,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: origin,
                          width: 40,
                          height: 44,
                          child: Icon(
                            Icons.storefront_rounded,
                            color: p.brandText,
                            size: 30,
                          ),
                        ),
                        Marker(
                          point: destination,
                          width: 40,
                          height: 44,
                          child: Icon(
                            Icons.location_pin,
                            color: p.danger,
                            size: 36,
                          ),
                        ),
                        if (current != null)
                          Marker(
                            point: current,
                            width: 44,
                            height: 44,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: p.brand,
                                shape: BoxShape.circle,
                                border: Border.all(color: p.card, width: 2),
                              ),
                              child: Icon(
                                Icons.local_shipping_rounded,
                                color: p.onBrand,
                                size: 23,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  left: 6,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10, color: Colors.black87),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          current == null
              ? 'Posisi simulasi belum tersedia. Garis hanya interpolasi lurus, bukan rute jalan.'
              : 'Garis hanya interpolasi lurus, bukan rute jalan.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: p.textSecondary),
        ),
      ],
    );
  }

  String _remainingTimeLabel(DeliveryTrackingModel tracking) {
    final status = OrderStatus.normalize(tracking.status);
    if (status == OrderStatus.arrived) return 'Pesanan telah tiba';
    if (status == OrderStatus.completed) return 'Pengiriman selesai';
    final seconds = tracking.estimatedRemainingSeconds;
    if (seconds == null) return 'Estimasi belum tersedia';
    if (seconds < 60) return 'Kurang dari 1 menit';
    final duration = Duration(seconds: seconds);
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60);
    if (hours > 0 && minutes > 0) return '$hours jam $minutes menit';
    if (hours > 0) return '$hours jam';
    return '$minutes menit';
  }
}

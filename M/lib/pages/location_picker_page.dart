import 'dart:async';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../models/delivery_location.dart';
import '../models/destination_resolution.dart';
import '../models/location_selection.dart';
import '../providers/location_picker_provider.dart';
import '../services/location_service.dart';

class LocationPickerPage extends StatelessWidget {
  const LocationPickerPage({
    super.key,
    this.initialLocation,
    this.initialAddress,
    this.locationService,
    this.matchDebounce = const Duration(milliseconds: 350),
  });

  final DeliveryLocation? initialLocation;
  final String? initialAddress;
  final LocationService? locationService;
  final Duration matchDebounce;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => LocationPickerProvider(
        initialLocation: initialLocation,
        initialAddress: initialAddress,
        locationService: locationService,
        matchDebounce: matchDebounce,
      ),
      child: const _LocationPickerView(),
    );
  }
}

class _LocationPickerView extends StatefulWidget {
  const _LocationPickerView();

  @override
  State<_LocationPickerView> createState() => _LocationPickerViewState();
}

class _LocationPickerViewState extends State<_LocationPickerView> {
  final _mapController = MapController();
  final _searchController = TextEditingController();
  LocationPickerProvider? _provider;
  bool _listening = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_listening) return;
    _provider = context.read<LocationPickerProvider>();
    _provider!.addListener(_syncQuery);
    _provider!.start();
    _listening = true;
  }

  @override
  void dispose() {
    _provider?.removeListener(_syncQuery);
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _syncQuery() {
    final query = _provider?.query ?? '';
    if (query.isEmpty || _searchController.text == query) return;
    _searchController.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
  }

  void _chooseSuggestion(LocationSuggestion suggestion) {
    FocusScope.of(context).unfocus();
    final point = _provider!.chooseSuggestion(suggestion);
    _moveMap(point);
  }

  Future<void> _useCurrentLocation() async {
    final result = await _provider!.useCurrentLocation();
    if (!mounted) return;
    if (result.point != null) _moveMap(result.point!);
    if (result.message != null) {
      _showLocationSnack(
        result.message!,
        action:
            result.failure == LocationFailure.permissionDeniedForever &&
                !kIsWeb &&
                (defaultTargetPlatform == TargetPlatform.android ||
                    defaultTargetPlatform == TargetPlatform.iOS)
            ? SnackBarAction(
                label: 'Pengaturan',
                onPressed: Geolocator.openAppSettings,
              )
            : null,
      );
    }
  }

  void _showLocationSnack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), action: action));
  }

  void _onMapEvent(MapEvent event) {
    if (event is MapEventMoveEnd) {
      _provider!.onMapMoved(event.camera.center, event.camera.zoom);
    }
  }

  void _moveMap(LatLng point) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _mapController.move(point, _provider!.zoom);
    });
  }

  void _zoomBy(double amount) {
    final nextZoom = _provider!.zoomBy(amount);
    _mapController.move(_mapController.camera.center, nextZoom);
  }

  void _confirmLocation() {
    final location = _provider!.confirmLocation();
    if (location == null) return;
    final resolution = _provider!.destinationResolution;
    Navigator.of(context).pop(
      LocationSelection(
        location: location,
        destination: _provider!.matchedDestination,
        matchStatus: resolution?.status,
        matchMessage: resolution?.message,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pilih Lokasi Pengiriman'),
        titleSpacing: 20,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tentukan lokasi penerimaan pesanan Anda',
                    style: text.bodyMedium?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Selector<
                    LocationPickerProvider,
                    ({
                      bool isSearching,
                      bool isLocating,
                      String? searchError,
                      List<LocationSuggestion> suggestions,
                    })
                  >(
                    selector: (_, provider) => (
                      isSearching: provider.isSearching,
                      isLocating: provider.isLocating,
                      searchError: provider.searchError,
                      suggestions: provider.suggestions,
                    ),
                    builder: (context, state, _) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _searchController,
                            onChanged: _provider!.onQueryChanged,
                            textInputAction: TextInputAction.search,
                            decoration: InputDecoration(
                              hintText: 'Cari alamat atau nama tempat',
                              prefixIcon: const Icon(Icons.search_rounded),
                              suffixIcon: state.isSearching
                                  ? const Padding(
                                      padding: EdgeInsets.all(14),
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : IconButton(
                                      tooltip: 'Gunakan lokasi saya',
                                      onPressed: state.isLocating
                                          ? null
                                          : _useCurrentLocation,
                                      icon: state.isLocating
                                          ? const SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(Icons.my_location),
                                    ),
                            ),
                          ),
                          if (state.searchError != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6, left: 12),
                              child: Text(
                                state.searchError!,
                                style: text.bodySmall?.copyWith(
                                  color: palette.danger,
                                ),
                              ),
                            ),
                          if (state.suggestions.isNotEmpty)
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 140),
                              child: Card(
                                margin: const EdgeInsets.only(top: 6),
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: state.suggestions.length,
                                  separatorBuilder: (_, _) =>
                                      const Divider(height: 1),
                                  itemBuilder: (context, index) {
                                    final suggestion = state.suggestions[index];
                                    return ListTile(
                                      dense: true,
                                      leading: const Icon(Icons.place_outlined),
                                      title: Text(
                                        suggestion.address,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onTap: () => _chooseSuggestion(suggestion),
                                    );
                                  },
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: Selector<
                LocationPickerProvider,
                ({
                  DeliveryLocation? location,
                  bool isLocating,
                  String? locationError,
                  bool mapTileError,
                  int mapTileRetry,
                })
              >(
                selector: (_, provider) => (
                  location: provider.location,
                  isLocating: provider.isLocating,
                  locationError: provider.locationError,
                  mapTileError: provider.mapTileError,
                  mapTileRetry: provider.mapTileRetry,
                ),
                builder: (context, state, _) {
                  if (state.location == null) {
                    return _MapPrompt(
                      onUseCurrentLocation: _useCurrentLocation,
                      isLocating: state.isLocating,
                      message: state.locationError,
                    );
                  }
                  return _buildMap(_provider!, palette);
                },
              ),
            ),
            Selector<
              LocationPickerProvider,
              ({
                DeliveryLocation? location,
                bool isResolvingAddress,
                bool isMatchingDestination,
                DestinationResolution? destinationResolution,
                String? locationError,
              })
            >(
              selector: (_, provider) => (
                location: provider.location,
                isResolvingAddress: provider.isResolvingAddress,
                isMatchingDestination: provider.isMatchingDestination,
                destinationResolution: provider.destinationResolution,
                locationError: provider.locationError,
              ),
              builder: (context, _, _) =>
                  _locationDetails(_provider!, palette, text),
            ),
            Selector<LocationPickerProvider, bool>(
              selector: (_, provider) => provider.canConfirm,
              builder: (context, canConfirm, _) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: canConfirm ? _confirmLocation : null,
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Gunakan Lokasi Ini'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(LocationPickerProvider provider, AppPalette palette) {
    final location = provider.location!;
    final center = LatLng(location.latitude, location.longitude);

    return Stack(
      children: [
        FlutterMap(
          key: ValueKey<int>(provider.mapTileRetry),
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: provider.zoom,
            minZoom: 3,
            maxZoom: 19,
            onMapEvent: _onMapEvent,
            onTap: (_, point) {
              _mapController.move(point, provider.zoom);
              provider.updateCenter(point);
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.example.tokotani',
              maxNativeZoom: 19,
              errorTileCallback: (_, _, _) => provider.markMapTileError(),
            ),
            Align(
              alignment: Alignment.bottomLeft,
              child: Container(
                margin: const EdgeInsets.all(6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.75),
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
        IgnorePointer(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 46),
              child: Icon(
                Icons.location_pin,
                size: 46,
                color: palette.warning,
                shadows: const [Shadow(color: Colors.black38, blurRadius: 5)],
              ),
            ),
          ),
        ),
        Positioned(
          right: 12,
          top: 12,
          child: Column(
            children: [
              _MapControl(
                icon: Icons.add,
                tooltip: 'Perbesar peta',
                onPressed: () => _zoomBy(1),
              ),
              const SizedBox(height: 8),
              _MapControl(
                icon: Icons.remove,
                tooltip: 'Perkecil peta',
                onPressed: () => _zoomBy(-1),
              ),
              const SizedBox(height: 8),
              _MapControl(
                icon: Icons.my_location,
                tooltip: 'Gunakan lokasi saya',
                onPressed: provider.isLocating ? null : _useCurrentLocation,
              ),
            ],
          ),
        ),
        if (provider.mapTileError)
          Positioned(
            left: 12,
            top: 12,
            child: ActionChip(
              avatar: const Icon(Icons.wifi_off_rounded, size: 18),
              label: const Text('Peta gagal dimuat · Coba lagi'),
              onPressed: provider.retryMapTiles,
            ),
          ),
        if (provider.isLocating)
          Positioned(
            left: 12,
            top: 12,
            child: Chip(
              avatar: const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              label: const Text('Mencari lokasi...'),
              backgroundColor: context.palette.surface,
            ),
          ),
      ],
    );
  }

  Widget _locationDetails(
    LocationPickerProvider provider,
    AppPalette palette,
    TextTheme text,
  ) {
    final location = provider.location;
    if (location == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Text(
          provider.locationError ??
              'Cari alamat atau gunakan lokasi GPS untuk memulai.',
          textAlign: TextAlign.center,
          style: text.bodySmall?.copyWith(color: palette.textSecondary),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.place_rounded, color: palette.brand),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  location.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              if (provider.isResolvingAddress)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Lat ${location.latitude.toStringAsFixed(6)} · '
            'Lon ${location.longitude.toStringAsFixed(6)}'
            '${location.accuracy == null ? '' : ' · ±${location.accuracy!.round()} m'}',
            style: text.bodySmall?.copyWith(color: palette.textSecondary),
          ),
          const SizedBox(height: 6),
          _destinationStatus(provider, palette, text),
          const SizedBox(height: 4),
          Text(
            'Geser peta atau ketuk titik lain untuk memilih ulang lokasi.',
            style: text.bodySmall?.copyWith(color: palette.textSecondary),
          ),
          if (provider.locationError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                provider.locationError!,
                style: text.bodySmall?.copyWith(color: palette.warning),
              ),
            ),
        ],
      ),
    );
  }

  Widget _destinationStatus(
    LocationPickerProvider provider,
    AppPalette palette,
    TextTheme text,
  ) {
    if (provider.isMatchingDestination) {
      return Row(
        children: [
          const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Mencocokkan tujuan pengiriman...',
              style: text.bodySmall?.copyWith(color: palette.textSecondary),
            ),
          ),
        ],
      );
    }

    final resolution = provider.destinationResolution;
    if (resolution == null) return const SizedBox.shrink();

    final matched = resolution.isMatched;
    final destination = resolution.destination;
    final message = matched && destination != null
        ? 'Tujuan otomatis: ${destination.label}'
        : resolution.message.isEmpty
        ? 'Tujuan pengiriman belum cocok otomatis. Pilih tujuan secara manual di checkout.'
        : resolution.message;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: matched ? palette.brandSoft : palette.neutralSoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            matched
                ? Icons.check_circle_outline_rounded
                : Icons.info_outline_rounded,
            size: 18,
            color: matched ? palette.brand : palette.warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: text.bodySmall?.copyWith(
                color: matched ? palette.brandText : palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPrompt extends StatelessWidget {
  const _MapPrompt({
    required this.onUseCurrentLocation,
    required this.isLocating,
    this.message,
  });

  final VoidCallback onUseCurrentLocation;
  final bool isLocating;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ColoredBox(
      color: palette.neutralSoft,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.map_outlined, size: 42, color: palette.brand),
              const SizedBox(height: 12),
              Text(
                message ??
                    'Cari alamat atau gunakan GPS untuk menampilkan peta. '
                        'Anda juga dapat memilih lokasi secara manual setelah peta terbuka.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: isLocating ? null : onUseCurrentLocation,
                icon: const Icon(Icons.my_location),
                label: Text(isLocating ? 'Mencari lokasi...' : 'Lokasi saya'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MapControl extends StatelessWidget {
  const _MapControl({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.palette.surface,
      elevation: 3,
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/formatters.dart';
import '../core/utils/order_status.dart';
import '../core/utils/ui.dart';
import '../models/administrative_address.dart';
import '../models/cart_item.dart';
import '../models/courier.dart';
import '../models/delivery_location.dart';
import '../models/location_selection.dart';
import '../models/order.dart';
import '../models/payment_method.dart';
import '../models/shipping_destination.dart';
import '../models/shipping_quote.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/order_provider.dart';
import '../providers/shipping_provider.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../widgets/app/app_card.dart';
import '../widgets/app/bottom_action_bar.dart';
import '../widgets/status/inline_banner.dart';
import '../widgets/app/morph_action_button.dart';
import '../widgets/product/option_tile.dart';
import '../helpers/product_asset_helper.dart';
import '../widgets/status/state_views.dart';
import 'location_picker_page.dart';
import 'order_detail_page.dart';

typedef _CartGate = ({
  bool hasLoaded,
  bool isLoading,
  String? errorMessage,
  bool isEmpty,
  bool hasSelection,
});

typedef _OptionsGate = ({
  bool isLoadingOptions,
  String? optionsError,
  bool couriersEmpty,
  bool paymentsEmpty,
});

typedef _AddressCheckoutState = ({
  DeliveryLocation? deliveryLocation,
  DateTime deliveryDate,
  bool isSubmitting,
  String? namaError,
  String? alamatError,
  String? latitudeError,
  String? longitudeError,
  String? accuracyError,
  String? tanggalError,
});

typedef _DestinationShippingState = ({
  bool isConfigured,
  bool hasMappedCouriers,
  ShippingDestination? destination,
  bool isSearching,
  String? searchError,
  List<ShippingDestination> destinations,
});

typedef _CourierCheckoutState = ({
  List<Courier> couriers,
  Courier? courier,
  String? courierError,
});

typedef _CourierShippingState = ({
  bool isLoadingStatus,
  String? statusError,
  bool isConfigured,
  bool hasMappedCouriers,
  String? quotesCourierCode,
  ShippingQuote? quote,
});

typedef _ServiceCheckoutState = ({Courier? courier, String? shippingError});

typedef _ServiceShippingState = ({
  bool isConfigured,
  ShippingDestination? destination,
  bool isLoadingQuotes,
  String? quoteError,
  List<ShippingQuote> quotes,
  ShippingQuote? quote,
  int weightGram,
  String? quotesCourierCode,
});

typedef _PaymentSectionState = ({
  List<PaymentMethod> payments,
  int? selectedPaymentId,
  String? paymentError,
});

typedef _SummaryCartState = ({
  List<CartItem> items,
  String selectionSignature,
  int selectedCount,
  int selectedSubtotal,
});

typedef _SummaryShippingState = ({
  bool isConfigured,
  ShippingQuote? quote,
  String? quotesCourierCode,
});

typedef _BottomBarCartState = ({
  bool hasLoaded,
  bool isEmpty,
  bool hasSelection,
  int selectedSubtotal,
});

typedef _BottomBarCheckoutState = ({
  bool isLoadingOptions,
  Courier? courier,
  bool hasPayment,
  String? paymentName,
  bool addressReady,
});

typedef _BottomBarShippingState = ({
  bool isLoadingStatus,
  bool isLoadingQuotes,
  bool isConfigured,
  ShippingDestination? destination,
  String? quotesCourierCode,
  ShippingQuote? quote,
});

/// Checkout satu halaman: alamat, tujuan ongkir, kurir, pembayaran, ringkasan.
/// Total akhir ditentukan server; angka di sini hanya perkiraan.
class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartProvider>();
    final auth = context.read<AuthProvider>();
    final orders = context.read<OrderProvider>();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => CheckoutProvider(cart, auth, orders)..loadOptions(),
        ),
        ChangeNotifierProvider(create: (_) => ShippingProvider()..loadStatus()),
      ],
      child: const _CheckoutView(),
    );
  }
}

class _CheckoutView extends StatefulWidget {
  const _CheckoutView();

  @override
  State<_CheckoutView> createState() => _CheckoutViewState();
}

class _CheckoutViewState extends State<_CheckoutView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _destinationSearch = TextEditingController();
  String? _destinationMatchNote;
  bool _destinationAutoMatched = false;
  bool _courierChosen = false;
  CartProvider? _cart;
  String? _cartSignature;
  bool _cartInvalidationScheduled = false;
  int _savedAddressSeq = 0;

  /// Pesanan yang sudah diterima server, disimpan sampai animasi sukses
  /// selesai lalu halaman berpindah.
  OrderModel? _createdOrder;

  @override
  void initState() {
    super.initState();
    _prefill();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CartProvider>().loadIfStale();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final cart = context.read<CartProvider>();
    if (identical(cart, _cart)) return;
    _cart?.removeListener(_onCartChanged);
    _cart = cart..addListener(_onCartChanged);
    _cartSignature = _signatureOf(cart);
  }

  void _onCartChanged() {
    if (!mounted) return;
    final signature = _signatureOf(_cart!);
    if (_cartSignature == signature) return;
    _cartSignature = signature;
    if (_cartInvalidationScheduled) return;
    _cartInvalidationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _cartInvalidationScheduled = false;
      if (!mounted) return;
      final shipping = context.read<ShippingProvider>();
      final checkout = context.read<CheckoutProvider>();
      shipping.invalidateQuotes();
      if (_courierChosen) {
        unawaited(_loadServicesForCourier(checkout.courier));
      }
    });
  }

  bool _addressReady(CheckoutProvider checkout) =>
      checkout.deliveryLocation != null &&
      _name.text.trim().isNotEmpty &&
      _address.text.trim().length >= 10;

  String _signatureOf(CartProvider cart) {
    final entries = [
      for (final item in cart.selectedItems) '${item.produkId}:${item.jumlah}',
    ]..sort();
    return entries.join('|');
  }

  @override
  void dispose() {
    _cart?.removeListener(_onCartChanged);
    _name.dispose();
    _address.dispose();
    _destinationSearch.dispose();
    super.dispose();
  }

  Future<void> _prefill() async {
    final auth = context.read<AuthProvider>();
    final accountName = auth.user?['name']?.toString() ?? '';
    if (_name.text.isEmpty) {
      _name.text = accountName;
    }

    List<Map<String, dynamic>> addresses;
    try {
      addresses = await ApiService.getAddresses();
    } on ApiException catch (error) {
      if (!mounted) return;
      addresses = const <Map<String, dynamic>>[];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memuat alamat tersimpan: ${error.message}'),
        ),
      );
    } catch (_) {
      addresses = const <Map<String, dynamic>>[];
    }
    if (!mounted) return;
    if (_address.text.isEmpty && addresses.isNotEmpty) {
      final first = addresses.first;
      final parsed = _parseSavedAddress(first);
      final location = parsed.location;
      if (location != null) {
        _address.text = location.address;
        await _applySavedAddressLocation(first, location);
      } else {
        _address.text = first['alamat']?.toString().trim() ?? '';
      }
    }
  }

  ({DeliveryLocation? location, String? error}) _parseSavedAddress(
    Map<String, dynamic> raw,
  ) {
    final addr = raw['alamat']?.toString().trim() ?? '';
    final lat = double.tryParse('${raw['latitude']}');
    final lng = double.tryParse('${raw['longitude']}');
    if (addr.isEmpty) {
      return (
        location: null,
        error: 'Alamat tersimpan tidak memiliki teks',
      );
    }
    if (lat == null || lng == null) {
      return (
        location: null,
        error: 'Data koordinat alamat tersimpan tidak valid',
      );
    }
    String? optional(String key) {
      final value = raw[key]?.toString().trim() ?? '';
      return value.isEmpty ? null : value;
    }

    final location = DeliveryLocation(
      address: addr,
      latitude: lat,
      longitude: lng,
      village: optional('village'),
      district: optional('district'),
      city: optional('city'),
      province: optional('province'),
      postalCode: optional('postal_code'),
    );
    if (!location.isValid) {
      return (
        location: null,
        error: 'Koordinat alamat tersimpan di luar jangkauan valid',
      );
    }
    return (location: location, error: null);
  }

  /// Menerapkan alamat tersimpan dan mencocokkan tujuan RajaOngkir.
  ///
  /// Tujuan memakai cache `destination_id` bila tersedia; jika belum, komponen
  /// wilayah alamat diresolusi ke destination. Bila gagal, pengguna tetap bisa
  /// memilih tujuan secara manual.
  Future<void> _applySavedAddressLocation(
    Map<String, dynamic> raw,
    DeliveryLocation location,
  ) async {
    final seq = ++_savedAddressSeq;
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    checkout.setDeliveryLocation(location);
    _address.text = location.address;
    shipping.clearDestination();
    _destinationSearch.text = '';
    setState(() {
      _destinationAutoMatched = false;
      _destinationMatchNote = 'Mencocokkan alamat dengan tujuan pengiriman...';
    });

    ShippingDestination? destination;
    String? note;

    final savedDestinationId = int.tryParse('${raw['destination_id']}');
    final savedDestinationLabel =
        raw['destination_label']?.toString().trim() ?? '';
    if (savedDestinationId != null &&
        savedDestinationId > 0 &&
        savedDestinationLabel.isNotEmpty) {
      destination = ShippingDestination(
        id: savedDestinationId,
        label: savedDestinationLabel,
        provinceName: location.province,
        cityName: location.city,
        districtName: location.district,
        subdistrictName: location.village,
        zipCode: location.postalCode,
      );
    } else {
      var admin = AdministrativeAddress(
        address: location.address,
        village: location.village,
        district: location.district,
        city: location.city,
        province: location.province,
        postalCode: location.postalCode,
      );
      if (!admin.canResolve) {
        try {
          final details = await LocationService().reverseGeocodeDetails(
            location.latitude,
            location.longitude,
          );
          if (!mounted || seq != _savedAddressSeq) return;
          admin = AdministrativeAddress(
            address: admin.address.trim().isNotEmpty
                ? admin.address
                : details.address,
            village: admin.village ?? details.village,
            district: admin.district ?? details.district,
            city: admin.city ?? details.city,
            province: admin.province ?? details.province,
            postalCode: admin.postalCode ?? details.postalCode,
          );
        } catch (_) {
          // Geocoding perangkat tidak tersedia; pengguna dapat memilih manual.
        }
      }
      if (!mounted || seq != _savedAddressSeq) return;
      if (admin.canResolve) {
        try {
          final resolution = await ApiService.resolveShippingDestination(
            admin,
            timeout: const Duration(seconds: 8),
          );
          if (!mounted || seq != _savedAddressSeq) return;
          if (resolution.isMatched) {
            destination = resolution.destination;
          } else {
            note = resolution.message.trim().isNotEmpty
                ? resolution.message.trim()
                : 'Tujuan pengiriman belum cocok. Cari tujuan secara manual.';
          }
        } on ApiException catch (error) {
          if (!mounted || seq != _savedAddressSeq) return;
          note = error.message;
        } catch (_) {
          if (!mounted || seq != _savedAddressSeq) return;
          note =
              'Tujuan pengiriman belum dapat dicocokkan. Cari tujuan secara manual.';
        }
      } else {
        note =
            'Data wilayah alamat tersimpan belum lengkap. Cari tujuan pengiriman secara manual.';
      }
    }

    if (!mounted || seq != _savedAddressSeq) return;
    if (destination != null) {
      shipping.selectDestination(destination);
      checkout.clearShippingErrors();
      _destinationSearch.text = destination.label;
      setState(() {
        _destinationAutoMatched = true;
        _destinationMatchNote = null;
      });
      if (_courierChosen) {
        unawaited(_loadServicesForCourier(checkout.courier));
      }
    } else {
      setState(() {
        _destinationAutoMatched = false;
        _destinationMatchNote =
            note ?? 'Tujuan belum dipilih. Cari tujuan secara manual.';
      });
    }
  }

  Future<void> _selectSavedAddress() async {
    try {
      final list = await ApiService.getAddresses();
      if (!mounted) return;
      if (list.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Belum ada alamat tersimpan di Profil.'),
          ),
        );
        return;
      }
      final chosen = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Pilih Alamat Tersimpan'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: list.length,
              separatorBuilder: (_, _) => const Divider(height: 8),
              itemBuilder: (_, i) {
                final item = list[i];
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.location_on_outlined),
                  title: Text(item['label']?.toString() ?? ''),
                  subtitle: Text(item['alamat']?.toString() ?? ''),
                  onTap: () => Navigator.pop(ctx, item),
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
          ],
        ),
      );
      if (!mounted || chosen == null) return;
      final parsed = _parseSavedAddress(chosen);
      final location = parsed.location;
      if (location == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(parsed.error ?? 'Alamat tersimpan tidak valid')),
        );
        return;
      }
      await _applySavedAddressLocation(chosen, location);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat alamat tersimpan: $e')),
      );
    }
  }

  Future<void> _selectDeliveryLocation() async {
    _savedAddressSeq++;
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    final selection = await Navigator.of(context).push<LocationSelection>(
      AppRoute<LocationSelection>(
        builder: (_) => LocationPickerPage(
          initialLocation: checkout.deliveryLocation,
          initialAddress: _address.text.trim(),
        ),
      ),
    );
    if (!mounted || selection == null || !selection.location.isValid) return;

    checkout.setDeliveryLocation(selection.location);
    _address.text = selection.location.address;

    final destination = selection.destination;
    if (destination != null) {
      shipping.selectDestination(destination);
      checkout.clearShippingErrors();
      _destinationSearch.text = destination.label;
      setState(() {
        _destinationAutoMatched = true;
        _destinationMatchNote = null;
      });
      if (_courierChosen) {
        unawaited(_loadServicesForCourier(checkout.courier));
      }
    } else {
      shipping.clearDestination();
      _destinationSearch.text = '';
      setState(() {
        _destinationAutoMatched = false;
        _destinationMatchNote =
            selection.matchMessage ??
            'Tujuan belum cocok otomatis. Cari tujuan secara manual.';
      });
    }
  }

  Future<void> _pickDate() async {
    final checkout = context.read<CheckoutProvider>();
    final today = DateTime.now();
    final first = DateTime(today.year, today.month, today.day);
    final current = checkout.deliveryDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(first) ? first : current,
      firstDate: first,
      lastDate: first.add(const Duration(days: 30)),
      helpText: 'Tanggal pengiriman',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null && mounted) checkout.setDeliveryDate(picked);
  }

  Future<void> _loadServicesForCourier(Courier? courier) async {
    if (!mounted) return;
    final shipping = context.read<ShippingProvider>();
    if (courier == null ||
        !courier.hasRajaOngkirCode ||
        !shipping.isConfigured ||
        shipping.destination == null) {
      return;
    }
    final cart = context.read<CartProvider>();
    await shipping.loadQuotesForCourier(
      courierCode: courier.kode!,
      items: [
        for (final item in cart.selectedItems)
          {'product_id': item.produkId, 'quantity': item.jumlah},
      ],
    );
  }

  Future<void> _reloadServices() async {
    if (!mounted) return;
    final checkout = context.read<CheckoutProvider>();
    await _loadServicesForCourier(checkout.courier);
  }

  void _selectDestination(ShippingDestination destination) {
    _savedAddressSeq++;
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    shipping.selectDestination(destination);
    checkout.clearShippingErrors();
    _destinationSearch.text = destination.label;
    if (_destinationMatchNote != null || _destinationAutoMatched) {
      setState(() {
        _destinationMatchNote = null;
        _destinationAutoMatched = false;
      });
    }
    if (_courierChosen) {
      unawaited(_loadServicesForCourier(checkout.courier));
    }
  }

  void _selectCourier(Courier courier) {
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    final changed = checkout.courier?.id != courier.id;
    setState(() => _courierChosen = true);
    checkout.selectCourier(courier);
    checkout.clearShippingErrors();
    if (changed) {
      shipping.invalidateQuotes();
    }
    unawaited(_loadServicesForCourier(courier));
  }

  void _selectQuote(ShippingQuote quote) {
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    Courier? matched;
    for (final courier in checkout.couriers) {
      if (courier.kode == quote.courierCode) {
        matched = courier;
        break;
      }
    }
    if (matched == null) {
      showAppSnack(
        context,
        'Kurir untuk layanan ini belum aktif. Pilih layanan lain.',
        error: true,
      );
      return;
    }
    setState(() => _courierChosen = true);
    shipping.selectQuote(quote);
    checkout.selectCourier(matched);
    checkout.clearShippingErrors();
  }

  Future<bool> _submit() async {
    final cart = context.read<CartProvider>();
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    if (checkout.isSubmitting) return false;
    if (cart.isEmpty) {
      showAppSnack(context, 'Keranjang kosong.', error: true);
      return false;
    }
    if (!cart.hasSelection) {
      showAppSnack(
        context,
        'Pilih minimal satu produk di keranjang sebelum checkout.',
        error: true,
      );
      return false;
    }
    final deliveryLocation = checkout.deliveryLocation;
    if (deliveryLocation == null || !deliveryLocation.isValid) {
      await _selectDeliveryLocation();
      return false;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return false;
    final courier = checkout.courier;
    final payment = checkout.payment;
    if (courier == null || payment == null) {
      showAppSnack(context, 'Pilih kurir dan metode pembayaran.', error: true);
      return false;
    }

    final needsQuote = shipping.isConfigured && courier.hasRajaOngkirCode;
    final quote = shipping.quote;
    final quoteMatches = quote != null && quote.courierCode == courier.kode;
    if (needsQuote && (shipping.destination == null || !quoteMatches)) {
      showAppSnack(
        context,
        'Pilih tujuan dan layanan pengiriman terlebih dahulu.',
        error: true,
      );
      return false;
    }

    FocusScope.of(context).unfocus();
    final order = await checkout.submit(
      recipient: _name.text.trim(),
      address: _address.text.trim(),
      location: deliveryLocation,
      courier: courier,
      payment: payment,
      shipping: needsQuote && quoteMatches
          ? {
              'destination_id': shipping.destination!.id,
              'courier_code': quote.courierCode,
              'service': quote.service,
            }
          : null,
      destinationId: needsQuote && quoteMatches
          ? shipping.destination?.id
          : null,
      destinationLabel: needsQuote && quoteMatches
          ? shipping.destination?.label
          : null,
    );
    if (!mounted) return false;
    if (order == null) {
      if (checkout.serverErrors.isNotEmpty) {
        _formKey.currentState?.validate();
      }
      return false;
    }

    _createdOrder = order;
    return true;
  }

  /// Dipanggil setelah animasi sukses tombol selesai.
  Future<void> _afterOrderCreated() async {
    final order = _createdOrder;
    if (!mounted || order == null) return;
    showAppSnack(context, 'Pesanan berhasil dibuat.');
    context.read<OrderProvider>().upsert(order);
    await context.read<OrderProvider>().loadOrders();
    if (!mounted) return;
    context.read<NavigationProvider>().select(AppTab.orders);
    await Navigator.of(context).pushReplacement(
      AppRoute<void>(
        builder: (_) =>
            OrderDetailPage(orderId: order.id, initialOrder: order),
      ),
    );
  }

  String _structuredAddress(DeliveryLocation location) {
    final values = <String>[
      if ((location.village ?? '').trim().isNotEmpty)
        'Kel./Desa ${location.village!.trim()}',
      if ((location.district ?? '').trim().isNotEmpty)
        'Kec. ${location.district!.trim()}',
      if ((location.city ?? '').trim().isNotEmpty) location.city!.trim(),
      if ((location.province ?? '').trim().isNotEmpty)
        location.province!.trim(),
      if ((location.postalCode ?? '').trim().isNotEmpty)
        location.postalCode!.trim(),
    ];
    if (values.isEmpty) return location.address;
    final seen = <String>{};
    final unique = <String>[];
    for (final value in values) {
      if (seen.add(value.toLowerCase())) unique.add(value);
    }
    return unique.join(', ');
  }

  Widget _serviceSection({
    required _ServiceShippingState shipping,
    required Courier? selectedCourier,
    required bool quoteMatchesCourier,
    required AppPalette palette,
    required TextTheme text,
  }) {
    if (selectedCourier == null) {
      return Text(
        'Pilih kurir terlebih dahulu untuk melihat layanan pengiriman.',
        style: text.bodySmall?.copyWith(color: palette.textSecondary),
      );
    }
    if (!selectedCourier.hasRajaOngkirCode) {
      return Text(
        'Kurir toko memakai tarif tetap ${formatRupiah(selectedCourier.tarif)}.',
        style: text.bodySmall?.copyWith(color: palette.textSecondary),
      );
    }
    if (!shipping.isConfigured) {
      return Text(
        'Ongkir otomatis belum aktif. Tarif kurir toko digunakan.',
        style: text.bodySmall?.copyWith(color: palette.warning),
      );
    }
    if (shipping.destination == null) {
      return Text(
        'Pilih tujuan pengiriman pada bagian Alamat Pengiriman terlebih dahulu.',
        style: text.bodySmall?.copyWith(color: palette.textSecondary),
      );
    }
    if (shipping.isLoadingQuotes) {
      return Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Memuat layanan ${selectedCourier.nama}...',
              style: text.bodySmall?.copyWith(color: palette.textSecondary),
            ),
          ),
        ],
      );
    }
    if (shipping.quoteError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            shipping.quoteError!,
            style: text.bodySmall?.copyWith(color: palette.danger),
          ),
          TextButton.icon(
            onPressed: _reloadServices,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba lagi'),
          ),
        ],
      );
    }

    final quotes = shipping.quotes
        .where((quote) => quote.courierCode == selectedCourier.kode)
        .toList(growable: false);
    if (quotes.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Belum ada layanan pengiriman untuk kurir dan tujuan ini.',
            style: text.bodySmall?.copyWith(color: palette.textSecondary),
          ),
          TextButton.icon(
            onPressed: _reloadServices,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba lagi'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final quote in quotes) ...[
          OptionTile(
            title: quote.label,
            subtitle: [
              if ((quote.description ?? '').trim().isNotEmpty)
                quote.description!,
              if ((quote.etd ?? '').trim().isNotEmpty) 'Estimasi ${quote.etd}',
            ].join(' · '),
            trailing: formatRupiah(quote.cost),
            selected:
                quoteMatchesCourier &&
                shipping.quote?.courierCode == quote.courierCode &&
                shipping.quote?.service == quote.service,
            onTap: () => _selectQuote(quote),
          ),
          const SizedBox(height: 8),
        ],
        if (shipping.weightGram > 0)
          Text(
            'Berat total: ${shipping.weightGram} gram',
            style: text.bodySmall?.copyWith(color: palette.textSecondary),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout'), titleSpacing: 20),
      body: _buildBody(context, p, text),
      bottomNavigationBar: _buildBottomBar(context),
    );
  }

  Widget _buildBody(BuildContext context, AppPalette p, TextTheme text) {
    return Selector<CartProvider, _CartGate>(
      selector: (_, cart) => (
        hasLoaded: cart.hasLoaded,
        isLoading: cart.isLoading,
        errorMessage: cart.errorMessage,
        isEmpty: cart.isEmpty,
        hasSelection: cart.hasSelection,
      ),
      builder: (context, cartState, _) {
        if (!cartState.hasLoaded && cartState.isLoading) {
          return const LoadingView();
        }
        if (!cartState.hasLoaded && cartState.errorMessage != null) {
          return ErrorView(
            message: cartState.errorMessage!,
            onRetry: context.read<CartProvider>().loadCart,
          );
        }
        if (cartState.isEmpty) {
          return EmptyView(
            icon: Icons.shopping_basket_outlined,
            title: 'Keranjang kosong',
            message: 'Tambahkan produk dulu sebelum checkout.',
            actionLabel: 'Belanja Sekarang',
            onAction: () {
              Navigator.of(context).popUntil((route) => route.isFirst);
              context.read<NavigationProvider>().select(AppTab.products);
            },
          );
        }
        if (!cartState.hasSelection) {
          return EmptyView(
            icon: Icons.check_box_outline_blank_rounded,
            title: 'Belum ada produk dipilih',
            message:
                'Centang produk yang ingin dibeli di keranjang. Produk lain tetap tersimpan.',
            actionLabel: 'Kembali ke Keranjang',
            onAction: () => Navigator.of(context).maybePop(),
          );
        }
        return Selector<CheckoutProvider, _OptionsGate>(
          selector: (_, checkout) => (
            isLoadingOptions: checkout.isLoadingOptions,
            optionsError: checkout.optionsError,
            couriersEmpty: checkout.couriers.isEmpty,
            paymentsEmpty: checkout.payments.isEmpty,
          ),
          builder: (context, options, _) {
            if (options.isLoadingOptions) return const LoadingView();
            if (options.optionsError != null &&
                (options.couriersEmpty || options.paymentsEmpty)) {
              return ErrorView(
                message: options.optionsError!,
                onRetry: context.read<CheckoutProvider>().loadOptions,
              );
            }
            return _buildForm(context, p, text);
          },
        );
      },
    );
  }

  Widget _buildForm(BuildContext context, AppPalette p, TextTheme text) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          const SizedBox(height: AppSpacing.lg),
          Selector<CheckoutProvider, String?>(
            selector: (_, checkout) => checkout.conflictMessage,
            builder: (context, conflict, _) {
              if (conflict == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: InlineBanner(
                  title: 'Stok atau harga berubah',
                  message: conflict,
                  tone: StatusTone.warning,
                  icon: Icons.warning_amber_rounded,
                  actionLabel: 'Periksa keranjang',
                  onAction: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
                    context.read<NavigationProvider>().select(AppTab.cart);
                  },
                ),
              );
            },
          ),
          Selector<CheckoutProvider, String?>(
            selector: (_, checkout) => checkout.generalError,
            builder: (context, error, _) {
              if (error == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: InlineBanner(message: error),
              );
            },
          ),
          _buildAddressSection(p, text),
          const SizedBox(height: AppSpacing.md + 2),
          _buildCourierSection(p, text),
          _buildServiceSwitcher(p, text),
          const SizedBox(height: AppSpacing.md + 2),
          _buildPaymentSection(),
          const SizedBox(height: AppSpacing.md + 2),
          _buildSummarySection(p, text),
        ],
      ),
    );
  }

  Widget _buildAddressSection(AppPalette p, TextTheme text) {
    return Selector<CheckoutProvider, _AddressCheckoutState>(
      selector: (_, checkout) => (
        deliveryLocation: checkout.deliveryLocation,
        deliveryDate: checkout.deliveryDate,
        isSubmitting: checkout.isSubmitting,
        namaError: checkout.serverErrors['nama_penerima'],
        alamatError: checkout.serverErrors['alamat_penerima'],
        latitudeError: checkout.serverErrors['latitude'],
        longitudeError: checkout.serverErrors['longitude'],
        accuracyError: checkout.serverErrors['accuracy'],
        tanggalError: checkout.serverErrors['tanggal_antar'],
      ),
      builder: (context, state, _) {
        final checkout = context.read<CheckoutProvider>();
        final location = state.deliveryLocation;
        final coordinateError =
            state.latitudeError ?? state.longitudeError ?? state.accuracyError;
        return _Section(
          icon: Icons.location_on_outlined,
          title: 'Alamat Pengiriman',
          child: Column(
            children: [
              if (location != null) ...[
                _LocationPreviewMap(location: location),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Nama penerima',
                  errorText: state.namaError,
                ),
                onChanged: (_) => checkout.clearFieldError('nama_penerima'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama penerima wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _address,
                minLines: 2,
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                decoration: InputDecoration(
                  labelText: 'Alamat lengkap',
                  alignLabelWithHint: true,
                  errorText: state.alamatError,
                ),
                onChanged: (_) => checkout.clearFieldError('alamat_penerima'),
                validator: (v) {
                  final value = v?.trim() ?? '';
                  if (value.isEmpty) return 'Alamat wajib diisi';
                  if (value.length < 10) {
                    return 'Tulis alamat selengkapnya (min. 10 karakter)';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: state.isSubmitting
                        ? null
                        : _selectDeliveryLocation,
                    icon: const Icon(Icons.map_outlined),
                    label: Text(
                      location == null ? 'Pilih Lokasi di Peta' : 'Ubah Lokasi',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: state.isSubmitting ? null : _selectSavedAddress,
                    icon: const Icon(Icons.bookmark_outline, size: 18),
                    label: const Text('Pilih Alamat Tersimpan'),
                  ),
                ],
              ),
              if (location != null) ...[
                const SizedBox(height: 4),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.brandSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _structuredAddress(location),
                        style: text.bodySmall?.copyWith(
                          color: p.brandText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Lat ${location.latitude.toStringAsFixed(6)} · '
                        'Lon ${location.longitude.toStringAsFixed(6)}'
                        '${location.accuracy == null ? '' : ' · akurasi ±${location.accuracy!.round()} m'}',
                        style: text.bodySmall?.copyWith(color: p.brandText),
                      ),
                    ],
                  ),
                ),
              ],
              if (coordinateError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    coordinateError,
                    style: text.bodySmall?.copyWith(color: p.danger),
                  ),
                ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: InputDecoration(
                    labelText: 'Tanggal pengiriman',
                    errorText: state.tanggalError,
                    suffixIcon: const Icon(Icons.calendar_today_outlined),
                  ),
                  child: Text(
                    formatDate(toApiDate(state.deliveryDate)),
                    style: text.bodyLarge,
                  ),
                ),
              ),
              Selector<ShippingProvider, _DestinationShippingState>(
                selector: (_, shipping) => (
                  isConfigured: shipping.isConfigured,
                  hasMappedCouriers: shipping.hasMappedCouriers,
                  destination: shipping.destination,
                  isSearching: shipping.isSearching,
                  searchError: shipping.searchError,
                  destinations: shipping.destinations,
                ),
                builder: (context, shippingState, _) {
                  if (!shippingState.isConfigured ||
                      !shippingState.hasMappedCouriers) {
                    return const SizedBox.shrink();
                  }
                  final shipping = context.read<ShippingProvider>();
                  final destination = shippingState.destination;
                  return Column(
                    children: [
                      const SizedBox(height: 16),
                      const Divider(height: 1),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.explore_outlined,
                            size: 18,
                            color: p.brandText,
                          ),
                          const SizedBox(width: 8),
                          Text('Tujuan Pengiriman', style: text.titleSmall),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (destination != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.brandSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 18,
                                color: p.brandText,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  '${_destinationAutoMatched ? 'Cocok otomatis' : 'Dipilih manual'}: '
                                  '${destination.label}',
                                  style: text.bodySmall?.copyWith(
                                    color: p.brandText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (_destinationMatchNote != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.neutralSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 18,
                                color: p.warning,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _destinationMatchNote!,
                                  style: text.bodySmall?.copyWith(
                                    color: p.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (location != null)
                        Text(
                          'Tujuan otomatis belum dipilih. Cari kecamatan atau kota tujuan secara manual.',
                          style: text.bodySmall?.copyWith(
                            color: p.textSecondary,
                          ),
                        ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _destinationSearch,
                        onChanged: shipping.searchDestinations,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: destination != null
                              ? 'Cari manual untuk mengganti tujuan'
                              : 'Cari kecamatan atau kota tujuan',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: shippingState.isSearching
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
                              : null,
                        ),
                      ),
                      if (shippingState.searchError != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 8),
                          child: Text(
                            shippingState.searchError!,
                            style: text.bodySmall?.copyWith(color: p.danger),
                          ),
                        ),
                      if (shippingState.destinations.isNotEmpty)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 180),
                          child: Card(
                            margin: const EdgeInsets.only(top: 6),
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: shippingState.destinations.length,
                              separatorBuilder: (_, _) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final destination =
                                    shippingState.destinations[index];
                                return ListTile(
                                  dense: true,
                                  leading: const Icon(Icons.place_outlined),
                                  title: Text(
                                    destination.label,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: destination.subtitle.isEmpty
                                      ? null
                                      : Text(destination.subtitle),
                                  onTap: () => _selectDestination(destination),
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
        );
      },
    );
  }

  Widget _buildCourierSection(AppPalette p, TextTheme text) {
    return Selector<CheckoutProvider, _CourierCheckoutState>(
      selector: (_, checkout) => (
        couriers: checkout.couriers,
        courier: checkout.courier,
        courierError: checkout.serverErrors['kurir_id'],
      ),
      builder: (context, checkoutState, _) {
        return Selector<ShippingProvider, _CourierShippingState>(
          selector: (_, shipping) => (
            isLoadingStatus: shipping.isLoadingStatus,
            statusError: shipping.statusError,
            isConfigured: shipping.isConfigured,
            hasMappedCouriers: shipping.hasMappedCouriers,
            quotesCourierCode: shipping.quotesCourierCode,
            quote: shipping.quote,
          ),
          builder: (context, shippingState, _) {
            final selectedCourier = checkoutState.courier;
            final selectedQuote = shippingState.quote;
            final quoteMatchesCourier =
                selectedQuote != null &&
                selectedCourier?.kode == selectedQuote.courierCode &&
                shippingState.quotesCourierCode == selectedCourier?.kode;
            final shippingNote = shippingState.isLoadingStatus
                ? 'Memeriksa layanan ongkir otomatis...'
                : shippingState.statusError != null
                ? 'Status ongkir otomatis tidak dapat diperiksa; tarif kurir toko digunakan.'
                : shippingState.isConfigured
                ? shippingState.hasMappedCouriers
                      ? 'Ongkir otomatis dihitung backend dari tujuan dan berat produk.'
                      : 'Belum ada kurir dengan kode RajaOngkir; tarif toko digunakan.'
                : 'Ongkir otomatis belum aktif; tarif kurir toko digunakan.';
            return _Section(
              icon: Icons.local_shipping_outlined,
              title: 'Pilih Kurir',
              error: checkoutState.courierError,
              child: Column(
                children: [
                  if (shippingState.isLoadingStatus)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    )
                  else ...[
                    for (final courier in checkoutState.couriers) ...[
                      OptionTile(
                        title: courier.nama,
                        subtitle: courier.isExternal
                            ? 'Kurir eksternal · ongkir dihitung dari RajaOngkir'
                            : 'Kurir toko · tarif tetap',
                        trailing: courier.isExternal
                            ? (quoteMatchesCourier &&
                                      selectedCourier?.id == courier.id
                                  ? formatRupiah(selectedQuote.cost)
                                  : 'Pilih layanan')
                            : formatRupiah(courier.tarif),
                        selected: selectedCourier?.id == courier.id,
                        onTap: () => _selectCourier(courier),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        shippingNote,
                        style: text.bodySmall?.copyWith(
                          color: shippingState.statusError != null
                              ? p.warning
                              : p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildServiceSwitcher(AppPalette p, TextTheme text) {
    return Selector<CheckoutProvider, _ServiceCheckoutState>(
      selector: (_, checkout) => (
        courier: checkout.courier,
        shippingError:
            checkout.serverErrors['shipping.destination_id'] ??
            checkout.serverErrors['shipping.courier_code'] ??
            checkout.serverErrors['shipping.service'],
      ),
      builder: (context, checkoutState, _) {
        return AnimatedSwitcher(
          duration: AppMotion.interaction,
          switchInCurve: AppMotion.enterCurve,
          switchOutCurve: AppMotion.exitCurve,
          transitionBuilder: (child, animation) => SizeTransition(
            sizeFactor: animation,
            alignment: Alignment.topCenter,
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: _courierChosen
              ? Selector<ShippingProvider, _ServiceShippingState>(
                  key: const ValueKey<String>('shipping-services'),
                  selector: (_, shipping) => (
                    isConfigured: shipping.isConfigured,
                    destination: shipping.destination,
                    isLoadingQuotes: shipping.isLoadingQuotes,
                    quoteError: shipping.quoteError,
                    quotes: shipping.quotes,
                    quote: shipping.quote,
                    weightGram: shipping.weightGram,
                    quotesCourierCode: shipping.quotesCourierCode,
                  ),
                  builder: (context, shippingState, _) {
                    final selectedCourier = checkoutState.courier;
                    final selectedQuote = shippingState.quote;
                    final quoteMatchesCourier =
                        selectedQuote != null &&
                        selectedCourier?.kode == selectedQuote.courierCode &&
                        shippingState.quotesCourierCode ==
                            selectedCourier?.kode;
                    return Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: _Section(
                        icon: Icons.route_outlined,
                        title: 'Pilih Layanan Pengiriman',
                        error: checkoutState.shippingError,
                        child: _serviceSection(
                          shipping: shippingState,
                          selectedCourier: selectedCourier,
                          quoteMatchesCourier: quoteMatchesCourier,
                          palette: p,
                          text: text,
                        ),
                      ),
                    );
                  },
                )
              : const SizedBox.shrink(
                  key: ValueKey<String>('no-shipping-services'),
                ),
        );
      },
    );
  }

  Widget _buildPaymentSection() {
    return Selector<CheckoutProvider, _PaymentSectionState>(
      selector: (_, checkout) => (
        payments: checkout.payments,
        selectedPaymentId: checkout.payment?.id,
        paymentError: checkout.serverErrors['payment_method_id'],
      ),
      builder: (context, state, _) {
        final checkout = context.read<CheckoutProvider>();
        return _Section(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Metode Pembayaran',
          error: state.paymentError,
          child: Column(
            children: [
              for (final method in state.payments) ...[
                OptionTile(
                  title: method.nama,
                  subtitle: method.deskripsi,
                  selected: state.selectedPaymentId == method.id,
                  onTap: () => checkout.selectPayment(method),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummarySection(AppPalette p, TextTheme text) {
    return Selector<CartProvider, _SummaryCartState>(
      selector: (_, cart) {
        final selected = cart.selectedItems;
        return (
          items: cart.items,
          selectionSignature: [
            for (final item in selected)
              '${item.id}:${item.produkId}:${item.jumlah}:${item.harga}:${item.nama}:${item.satuanJual}:${item.foto}',
          ].join('|'),
          selectedCount: selected.length,
          selectedSubtotal: cart.selectedSubtotal,
        );
      },
      builder: (context, cartState, _) {
        final selectedItems = context.read<CartProvider>().selectedItems;
        return Selector<CheckoutProvider, Courier?>(
          selector: (_, checkout) => checkout.courier,
          builder: (context, selectedCourier, _) {
            return Selector<ShippingProvider, _SummaryShippingState>(
              selector: (_, shipping) => (
                isConfigured: shipping.isConfigured,
                quote: shipping.quote,
                quotesCourierCode: shipping.quotesCourierCode,
              ),
              builder: (context, shippingState, _) {
                final selectedQuote = shippingState.quote;
                final needsQuote =
                    shippingState.isConfigured &&
                    (selectedCourier?.hasRajaOngkirCode ?? false);
                final quoteMatchesCourier =
                    selectedQuote != null &&
                    selectedCourier?.kode == selectedQuote.courierCode &&
                    shippingState.quotesCourierCode == selectedCourier?.kode;
                final shippingCost = quoteMatchesCourier
                    ? selectedQuote.cost
                    : needsQuote
                    ? 0
                    : selectedCourier?.tarif ?? 0;
                final shippingCostLabel = needsQuote && !quoteMatchesCourier
                    ? '—'
                    : formatRupiah(shippingCost);
                return _Section(
                  icon: Icons.receipt_long_outlined,
                  title: 'Ringkasan Pesanan',
                  child: Column(
                    children: [
                      for (final item in selectedItems)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(
                                  AppRadius.sm,
                                ),
                                child: SizedBox(
                                  width: 46,
                                  height: 46,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      ColoredBox(color: p.sunken),
                                      ProductAssetHelper.buildImage(
                                        nama: item.nama,
                                        kategori: null,
                                        imagePath: item.foto,
                                        cacheWidth: 400,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm + 2),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.nama,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.titleSmall,
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      '${item.jumlah} ${item.satuanJual} × '
                                      '${formatRupiah(item.harga)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.bodySmall?.copyWith(
                                        color: p.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                formatRupiah(item.subtotal),
                                style: text.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      const Divider(height: 20),
                      _SummaryRow(
                        'Subtotal produk (${cartState.selectedCount})',
                        formatRupiah(cartState.selectedSubtotal),
                      ),
                      const SizedBox(height: 6),
                      _SummaryRow('Ongkos kirim', shippingCostLabel),
                      const SizedBox(height: 10),
                      _SummaryRow(
                        'Perkiraan total',
                        formatRupiah(cartState.selectedSubtotal + shippingCost),
                        bold: true,
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Total akhir dihitung server saat pesanan dibuat.',
                          style: text.bodySmall?.copyWith(
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_name, _address]),
      builder: (context, _) => Selector<CartProvider, _BottomBarCartState>(
        selector: (_, cart) => (
          hasLoaded: cart.hasLoaded,
          isEmpty: cart.isEmpty,
          hasSelection: cart.hasSelection,
          selectedSubtotal: cart.selectedSubtotal,
        ),
        builder: (context, cartState, _) {
          return Selector<CheckoutProvider, _BottomBarCheckoutState>(
            selector: (_, checkout) => (
              isLoadingOptions: checkout.isLoadingOptions,
              courier: checkout.courier,
              hasPayment: checkout.payment != null,
              paymentName: checkout.payment?.nama,
              addressReady: _addressReady(checkout),
            ),
            builder: (context, checkoutState, _) {
              return Selector<ShippingProvider, _BottomBarShippingState>(
                selector: (_, shipping) => (
                  isLoadingStatus: shipping.isLoadingStatus,
                  isLoadingQuotes: shipping.isLoadingQuotes,
                  isConfigured: shipping.isConfigured,
                  destination: shipping.destination,
                  quotesCourierCode: shipping.quotesCourierCode,
                  quote: shipping.quote,
                ),
                builder: (context, shippingState, _) {
                  final selectedCourier = checkoutState.courier;
                  final selectedQuote = shippingState.quote;
                  final needsQuote =
                      shippingState.isConfigured &&
                      (selectedCourier?.hasRajaOngkirCode ?? false);
                  final quoteMatchesCourier =
                      selectedQuote != null &&
                      selectedCourier?.kode == selectedQuote.courierCode &&
                      shippingState.quotesCourierCode == selectedCourier?.kode;
                  final shippingCost = quoteMatchesCourier
                      ? selectedQuote.cost
                      : needsQuote
                      ? 0
                      : selectedCourier?.tarif ?? 0;
                  final quoteReady =
                      !needsQuote ||
                      (shippingState.destination != null &&
                          quoteMatchesCourier);
                  final canSubmit =
                      cartState.hasLoaded &&
                      !cartState.isEmpty &&
                      cartState.hasSelection &&
                      !checkoutState.isLoadingOptions &&
                      !shippingState.isLoadingStatus &&
                      !shippingState.isLoadingQuotes &&
                      checkoutState.addressReady &&
                      selectedCourier != null &&
                      checkoutState.hasPayment &&
                      quoteReady;
                  if (!canSubmit) return const SizedBox.shrink();
                  final paymentName = (checkoutState.paymentName ?? '')
                      .toLowerCase();
                  final isImmediatePayment =
                      paymentName.contains('transfer') ||
                      paymentName.contains('bank') ||
                      paymentName.contains('midtrans');
                  return BottomActionBar(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: MorphActionButton(
                      label: isImmediatePayment
                          ? 'Bayar Sekarang'
                          : 'Buat Pesanan',
                      trailing: formatRupiah(
                        cartState.selectedSubtotal + shippingCost,
                      ),
                      loadingLabel: 'Memproses pesanan',
                      successLabel: 'Pesanan dibuat',
                      successHold: AppMotion.shortHold,
                      onPressed: _submit,
                      onSuccess: _afterOrderCreated,
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _LocationPreviewMap extends StatelessWidget {
  const _LocationPreviewMap({required this.location});

  final DeliveryLocation location;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final center = LatLng(location.latitude, location.longitude);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 150,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: 16,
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
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: center,
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.location_pin,
                            size: 40,
                            color: p.warning,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 6,
              bottom: 4,
              child: Text(
                '© OpenStreetMap',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: p.textSecondary,
                  backgroundColor: p.surface.withValues(alpha: 0.8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
    this.error,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                ),
                child: Icon(icon, size: AppIconSize.md, color: p.brandText),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(child: Text(title, style: text.titleMedium)),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                error!,
                style: text.bodySmall?.copyWith(color: p.danger),
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: bold
                ? text.titleSmall
                : text.bodyMedium?.copyWith(color: p.textSecondary),
          ),
        ),
        Text(
          value,
          style: bold
              ? text.titleMedium?.copyWith(color: p.brandText)
              : text.bodyMedium,
        ),
      ],
    );
  }
}

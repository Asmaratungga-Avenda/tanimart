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
import '../models/courier.dart';
import '../models/delivery_location.dart';
import '../models/location_selection.dart';
import '../models/order.dart';
import '../models/shipping_destination.dart';
import '../models/shipping_quote.dart';
import '../providers/address_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/order_provider.dart';
import '../providers/shipping_provider.dart';
import '../services/address_store.dart';
import '../widgets/app_card.dart';
import '../widgets/bottom_action_bar.dart';
import '../widgets/inline_banner.dart';
import '../widgets/motion/morph_action_button.dart';
import '../widgets/option_tile.dart';
import '../widgets/product_image.dart';
import '../widgets/state_views.dart';
import 'location_picker_page.dart';
import 'bank_selection_page.dart';
import 'order_detail_page.dart';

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

  /// Pesanan yang sudah diterima server, disimpan sampai animasi sukses
  /// selesai lalu halaman berpindah.
  OrderModel? _createdOrder;
  bool _createdUseMidtrans = false;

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
    final checkout = context.read<CheckoutProvider>();
    final addressProvider = context.read<AddressProvider>();
    final accountName = auth.user?['name']?.toString() ?? '';
    var saved = await AddressStore.load(auth.userId);
    saved ??= await addressProvider.fetchDefaultForCheckout();
    if (!mounted) return;
    if (_name.text.isEmpty) {
      _name.text = (saved?.name.isNotEmpty ?? false)
          ? saved!.name
          : accountName;
    }
    if (_address.text.isEmpty && saved != null) {
      _address.text = saved.address;
      final latitude = saved.latitude;
      final longitude = saved.longitude;
      if (latitude != null && longitude != null) {
        final location = DeliveryLocation(
          address: saved.address,
          latitude: latitude,
          longitude: longitude,
          accuracy: saved.accuracy,
          village: saved.village,
          district: saved.district,
          city: saved.city,
          province: saved.province,
          postalCode: saved.postalCode,
        );
        if (location.isValid) checkout.setDeliveryLocation(location);
      }
    }
  }

  Future<void> _selectDeliveryLocation() async {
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
    );
    if (!mounted) return false;
    if (order == null) {
      if (checkout.serverErrors.isNotEmpty) {
        _formKey.currentState?.validate();
      }
      return false;
    }

    final methodName = payment.nama.toLowerCase();
    _createdOrder = order;
    _createdUseMidtrans =
        methodName.contains('transfer') ||
        methodName.contains('bank') ||
        methodName.contains('midtrans');
    return true;
  }

  /// Dipanggil setelah animasi sukses tombol selesai.
  Future<void> _afterOrderCreated() async {
    final order = _createdOrder;
    if (!mounted || order == null) return;
    await Navigator.of(context).pushReplacement(
      AppRoute<void>(
        builder: (_) => _createdUseMidtrans
            ? BankSelectionPage(order: order)
            : OrderDetailPage(orderId: order.id, initialOrder: order),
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
    required ShippingProvider shipping,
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
    final cart = context.watch<CartProvider>();
    final checkout = context.watch<CheckoutProvider>();
    final shipping = context.watch<ShippingProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    final selectedCourier = checkout.courier;
    final selectedQuote = shipping.quote;
    final needsQuote =
        shipping.isConfigured && (selectedCourier?.hasRajaOngkirCode ?? false);
    final quoteMatchesCourier =
        selectedQuote != null &&
        selectedCourier?.kode == selectedQuote.courierCode &&
        shipping.quotesCourierCode == selectedCourier?.kode;
    final shippingCost = quoteMatchesCourier
        ? selectedQuote.cost
        : needsQuote
        ? 0
        : selectedCourier?.tarif ?? 0;
    final shippingCostLabel = needsQuote && !quoteMatchesCourier
        ? '—'
        : formatRupiah(shippingCost);
    final shippingError =
        checkout.serverErrors['shipping.destination_id'] ??
        checkout.serverErrors['shipping.courier_code'] ??
        checkout.serverErrors['shipping.service'];
    final shippingNote = shipping.isLoadingStatus
        ? 'Memeriksa layanan ongkir otomatis...'
        : shipping.statusError != null
        ? 'Status ongkir otomatis tidak dapat diperiksa; tarif kurir toko digunakan.'
        : shipping.isConfigured
        ? shipping.hasMappedCouriers
              ? 'Ongkir otomatis dihitung backend dari tujuan dan berat produk.'
              : 'Belum ada kurir dengan kode RajaOngkir; tarif toko digunakan.'
        : 'Ongkir otomatis belum aktif; tarif kurir toko digunakan.';

    Widget body;
    if (!cart.hasLoaded && cart.isLoading) {
      body = const LoadingView();
    } else if (!cart.hasLoaded && cart.errorMessage != null) {
      body = ErrorView(message: cart.errorMessage!, onRetry: cart.loadCart);
    } else if (cart.isEmpty) {
      body = EmptyView(
        icon: Icons.shopping_basket_outlined,
        title: 'Keranjang kosong',
        message: 'Tambahkan produk dulu sebelum checkout.',
        actionLabel: 'Belanja Sekarang',
        onAction: () {
          Navigator.of(context).popUntil((route) => route.isFirst);
          context.read<NavigationProvider>().select(AppTab.products);
        },
      );
    } else if (!cart.hasSelection) {
      body = EmptyView(
        icon: Icons.check_box_outline_blank_rounded,
        title: 'Belum ada produk dipilih',
        message:
            'Centang produk yang ingin dibeli di keranjang. Produk lain tetap tersimpan.',
        actionLabel: 'Kembali ke Keranjang',
        onAction: () => Navigator.of(context).maybePop(),
      );
    } else if (checkout.isLoadingOptions) {
      body = const LoadingView();
    } else if (checkout.optionsError != null &&
        (checkout.couriers.isEmpty || checkout.payments.isEmpty)) {
      body = ErrorView(
        message: checkout.optionsError!,
        onRetry: checkout.loadOptions,
      );
    } else {
      body = Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_name, _address]),
              builder: (context, _) => _CheckoutProgress(
                addressDone: _addressReady(checkout),
                courierDone: checkout.courier != null,
                paymentDone: checkout.payment != null,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (checkout.conflictMessage != null) ...[
              InlineBanner(
                title: 'Stok atau harga berubah',
                message: checkout.conflictMessage!,
                tone: StatusTone.warning,
                icon: Icons.warning_amber_rounded,
                actionLabel: 'Periksa keranjang',
                onAction: () {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                  context.read<NavigationProvider>().select(AppTab.cart);
                },
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (checkout.generalError != null) ...[
              InlineBanner(message: checkout.generalError!),
              const SizedBox(height: AppSpacing.md),
            ],
            _Section(
              icon: Icons.location_on_outlined,
              title: 'Alamat Pengiriman',
              child: Column(
                children: [
                  if (checkout.deliveryLocation != null) ...[
                    _LocationPreviewMap(location: checkout.deliveryLocation!),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: 'Nama penerima',
                      errorText: checkout.serverErrors['nama_penerima'],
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
                      errorText: checkout.serverErrors['alamat_penerima'],
                    ),
                    onChanged: (_) =>
                        checkout.clearFieldError('alamat_penerima'),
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
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: checkout.isSubmitting
                          ? null
                          : _selectDeliveryLocation,
                      icon: const Icon(Icons.map_outlined),
                      label: Text(
                        checkout.deliveryLocation == null
                            ? 'Pilih Lokasi di Peta'
                            : 'Ubah Lokasi',
                      ),
                    ),
                  ),
                  if (checkout.deliveryLocation != null) ...[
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
                            _structuredAddress(checkout.deliveryLocation!),
                            style: text.bodySmall?.copyWith(
                              color: p.brandText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Lat ${checkout.deliveryLocation!.latitude.toStringAsFixed(6)} · '
                            'Lon ${checkout.deliveryLocation!.longitude.toStringAsFixed(6)}'
                            '${checkout.deliveryLocation!.accuracy == null ? '' : ' · akurasi ±${checkout.deliveryLocation!.accuracy!.round()} m'}',
                            style: text.bodySmall?.copyWith(color: p.brandText),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (checkout.serverErrors['latitude'] != null ||
                      checkout.serverErrors['longitude'] != null ||
                      checkout.serverErrors['accuracy'] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        checkout.serverErrors['latitude'] ??
                            checkout.serverErrors['longitude'] ??
                            checkout.serverErrors['accuracy']!,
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
                        errorText: checkout.serverErrors['tanggal_antar'],
                        suffixIcon: const Icon(Icons.calendar_today_outlined),
                      ),
                      child: Text(
                        formatDate(toApiDate(checkout.deliveryDate)),
                        style: text.bodyLarge,
                      ),
                    ),
                  ),
                  if (shipping.isConfigured && shipping.hasMappedCouriers) ...[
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
                    if (shipping.destination != null)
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
                                '${shipping.destination!.label}',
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
                    else if (checkout.deliveryLocation != null)
                      Text(
                        'Tujuan otomatis belum dipilih. Cari kecamatan atau kota tujuan secara manual.',
                        style: text.bodySmall?.copyWith(color: p.textSecondary),
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _destinationSearch,
                      onChanged: shipping.searchDestinations,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: shipping.destination != null
                            ? 'Cari manual untuk mengganti tujuan'
                            : 'Cari kecamatan atau kota tujuan',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: shipping.isSearching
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
                    if (shipping.searchError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 8),
                        child: Text(
                          shipping.searchError!,
                          style: text.bodySmall?.copyWith(color: p.danger),
                        ),
                      ),
                    if (shipping.destinations.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 180),
                        child: Card(
                          margin: const EdgeInsets.only(top: 6),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: shipping.destinations.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final destination = shipping.destinations[index];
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
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md + 2),
            _Section(
              icon: Icons.local_shipping_outlined,
              title: 'Pilih Kurir',
              error: checkout.serverErrors['kurir_id'],
              child: Column(
                children: [
                  if (shipping.isLoadingStatus)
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
                    for (final courier in checkout.couriers) ...[
                      OptionTile(
                        title: courier.nama,
                        subtitle: courier.isExternal
                            ? 'Kurir eksternal · ongkir dihitung dari RajaOngkir'
                            : 'Kurir toko · tarif tetap',
                        trailing: courier.isExternal
                            ? (quoteMatchesCourier &&
                                      checkout.courier?.id == courier.id
                                  ? formatRupiah(selectedQuote.cost)
                                  : 'Pilih layanan')
                            : formatRupiah(courier.tarif),
                        selected: checkout.courier?.id == courier.id,
                        onTap: () => _selectCourier(courier),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        shippingNote,
                        style: text.bodySmall?.copyWith(
                          color: shipping.statusError != null
                              ? p.warning
                              : p.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: AppMotion.interaction,
              switchInCurve: AppMotion.enterCurve,
              switchOutCurve: AppMotion.exitCurve,
              transitionBuilder: (child, animation) => SizeTransition(
                sizeFactor: animation,
                alignment: Alignment.topCenter,
                child: FadeTransition(opacity: animation, child: child),
              ),
              child: _courierChosen
                  ? Padding(
                      key: const ValueKey<String>('shipping-services'),
                      padding: const EdgeInsets.only(top: 12),
                      child: _Section(
                        icon: Icons.route_outlined,
                        title: 'Pilih Layanan Pengiriman',
                        error: shippingError,
                        child: _serviceSection(
                          shipping: shipping,
                          selectedCourier: selectedCourier,
                          quoteMatchesCourier: quoteMatchesCourier,
                          palette: p,
                          text: text,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(
                      key: ValueKey<String>('no-shipping-services'),
                    ),
            ),
            const SizedBox(height: AppSpacing.md + 2),
            _Section(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Metode Pembayaran',
              error: checkout.serverErrors['payment_method_id'],
              child: Column(
                children: [
                  for (final method in checkout.payments) ...[
                    OptionTile(
                      title: method.nama,
                      subtitle: method.deskripsi,
                      selected: checkout.payment?.id == method.id,
                      onTap: () => checkout.selectPayment(method),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md + 2),
            _Section(
              icon: Icons.receipt_long_outlined,
              title: 'Ringkasan Pesanan',
              child: Column(
                children: [
                  for (final item in cart.selectedItems)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            child: SizedBox(
                              width: 46,
                              height: 46,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(color: p.sunken),
                                  ProductImage(
                                    url: item.foto,
                                    cacheWidth: 160,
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
                    'Subtotal produk (${cart.selectedCount})',
                    formatRupiah(cart.selectedSubtotal),
                  ),
                  const SizedBox(height: 6),
                  _SummaryRow('Ongkos kirim', shippingCostLabel),
                  const SizedBox(height: 10),
                  _SummaryRow(
                    'Perkiraan total',
                    formatRupiah(cart.selectedSubtotal + shippingCost),
                    bold: true,
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Total akhir dihitung server saat pesanan dibuat.',
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final quoteReady =
        !needsQuote || (shipping.destination != null && quoteMatchesCourier);
    final canSubmit =
        cart.hasLoaded &&
        !cart.isEmpty &&
        cart.hasSelection &&
        !checkout.isLoadingOptions &&
        !shipping.isLoadingStatus &&
        !shipping.isLoadingQuotes &&
        checkout.courier != null &&
        checkout.payment != null &&
        quoteReady;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout'), titleSpacing: 20),
      body: body,
      bottomNavigationBar: canSubmit
          ? BottomActionBar(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: MorphActionButton(
                label: 'Bayar Sekarang',
                trailing: formatRupiah(cart.selectedSubtotal + shippingCost),
                loadingLabel: 'Memproses pesanan',
                successLabel: 'Pesanan dibuat',
                successHold: AppMotion.shortHold,
                onPressed: _submit,
                onSuccess: _afterOrderCreated,
              ),
            )
          : null,
    );
  }
}

/// Empat langkah checkout: alamat, kurir, pembayaran, ringkasan. Status
/// mengikuti pilihan nyata pengguna, bukan urutan statis.
class _CheckoutProgress extends StatelessWidget {
  const _CheckoutProgress({
    required this.addressDone,
    required this.courierDone,
    required this.paymentDone,
  });

  final bool addressDone;
  final bool courierDone;
  final bool paymentDone;

  static const _labels = ['Alamat', 'Kurir', 'Pembayaran', 'Ringkasan'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final done = [addressDone, courierDone, paymentDone, true];
    var active = done.indexOf(false);
    if (active < 0) active = _labels.length - 1;

    return AppCard(
      padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _labels.length; i++)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: 26,
                    child: Row(
                      children: [
                        Expanded(
                          child: i == 0
                              ? const SizedBox.shrink()
                              : Container(
                                  height: 2,
                                  color: done[i - 1] ? p.brand : p.border,
                                ),
                        ),
                        _StepBubble(
                          index: i,
                          completed: done[i] && i < active,
                          active: i == active,
                        ),
                        Expanded(
                          child: i == _labels.length - 1
                              ? const SizedBox.shrink()
                              : Container(
                                  height: 2,
                                  color: done[i] ? p.brand : p.border,
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: text.labelSmall?.copyWith(
                      fontSize: 10.5,
                      height: 1.2,
                      color: i == active
                          ? p.textPrimary
                          : done[i] && i < active
                          ? p.brandText
                          : p.textMuted,
                      fontWeight: i == active
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StepBubble extends StatelessWidget {
  const _StepBubble({
    required this.index,
    required this.completed,
    required this.active,
  });

  final int index;
  final bool completed;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final background = completed
        ? p.brand
        : active
        ? p.accent
        : p.sunken;
    final foreground = completed
        ? p.onBrand
        : active
        ? p.onAccent
        : p.textMuted;
    return AnimatedContainer(
      duration: AppMotion.interaction,
      curve: AppMotion.springCurve,
      width: 26,
      height: 26,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: completed
          ? Icon(Icons.check_rounded, size: 16, color: foreground)
          : Text(
              '${index + 1}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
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

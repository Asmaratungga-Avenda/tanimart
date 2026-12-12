import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/utils/formatters.dart';
import '../core/utils/order_status.dart';
import '../core/utils/ui.dart';
import '../models/courier.dart';
import '../models/delivery_location.dart';
import '../models/location_selection.dart';
import '../models/shipping_destination.dart';
import '../models/shipping_quote.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/checkout_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/order_provider.dart';
import '../providers/shipping_provider.dart';
import '../services/address_store.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/inline_banner.dart';
import '../widgets/option_tile.dart';
import '../widgets/state_views.dart';
import 'location_picker_page.dart';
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

  @override
  void initState() {
    super.initState();
    _prefill();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CartProvider>().loadIfStale();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _destinationSearch.dispose();
    super.dispose();
  }

  Future<void> _prefill() async {
    final auth = context.read<AuthProvider>();
    final checkout = context.read<CheckoutProvider>();
    final accountName = auth.user?['name']?.toString() ?? '';
    final saved = await AddressStore.load(auth.userId);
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
        );
        if (location.isValid) checkout.setDeliveryLocation(location);
      }
    }
  }

  Future<void> _selectDeliveryLocation() async {
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    final selection = await Navigator.of(context).push<LocationSelection>(
      MaterialPageRoute<LocationSelection>(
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
        _destinationMatchNote =
            'Tujuan dipilih otomatis dari lokasi peta: ${destination.label}';
      });
      unawaited(_refreshQuotes());
    } else {
      shipping.clearDestination();
      _destinationSearch.text = '';
      setState(() {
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

  Future<void> _refreshQuotes() async {
    final cart = context.read<CartProvider>();
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    await shipping.loadQuotes(
      items: [
        for (final item in cart.items)
          {'product_id': item.produkId, 'quantity': item.jumlah},
      ],
      couriers: [
        for (final courier in checkout.couriers)
          if (courier.hasRajaOngkirCode) courier.kode!,
      ],
    );
  }

  void _selectDestination(ShippingDestination destination) {
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    shipping.selectDestination(destination);
    checkout.clearShippingErrors();
    _destinationSearch.text = destination.label;
    if (_destinationMatchNote != null) {
      setState(() => _destinationMatchNote = null);
    }
    unawaited(_refreshQuotes());
  }

  void _selectCourier(Courier courier) {
    final checkout = context.read<CheckoutProvider>();
    checkout.selectCourier(courier);
    checkout.clearShippingErrors();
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
    shipping.selectQuote(quote);
    checkout.selectCourier(matched);
    checkout.clearShippingErrors();
  }

  Future<void> _submit() async {
    final cart = context.read<CartProvider>();
    final checkout = context.read<CheckoutProvider>();
    final shipping = context.read<ShippingProvider>();
    if (checkout.isSubmitting) return;
    if (cart.isEmpty) {
      showAppSnack(context, 'Keranjang kosong.', error: true);
      return;
    }
    final deliveryLocation = checkout.deliveryLocation;
    if (deliveryLocation == null || !deliveryLocation.isValid) {
      await _selectDeliveryLocation();
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final courier = checkout.courier;
    final payment = checkout.payment;
    if (courier == null || payment == null) {
      showAppSnack(context, 'Pilih kurir dan metode pembayaran.', error: true);
      return;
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
      return;
    }

    FocusScope.of(context).unfocus();
    final navigator = Navigator.of(context);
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
    if (!mounted) return;
    if (order != null) {
      await navigator.pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              OrderDetailPage(orderId: order.id, initialOrder: order),
        ),
      );
    } else if (checkout.serverErrors.isNotEmpty) {
      _formKey.currentState?.validate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final checkout = context.watch<CheckoutProvider>();
    final shipping = context.watch<ShippingProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    final selectedQuote = shipping.quote;
    final quoteMatchesCourier =
        selectedQuote != null &&
        checkout.courier?.kode == selectedQuote.courierCode;
    final shippingCost = quoteMatchesCourier
        ? selectedQuote.cost
        : checkout.courier?.tarif ?? 0;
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
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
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
              const SizedBox(height: 12),
            ],
            if (checkout.generalError != null) ...[
              InlineBanner(message: checkout.generalError!),
              const SizedBox(height: 12),
            ],
            _Section(
              icon: Icons.location_on_outlined,
              title: 'Alamat Pengiriman',
              child: Column(
                children: [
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
                      child: Text(
                        'Lokasi terkonfirmasi · '
                        '${checkout.deliveryLocation!.latitude.toStringAsFixed(6)}, '
                        '${checkout.deliveryLocation!.longitude.toStringAsFixed(6)}'
                        '${checkout.deliveryLocation!.accuracy == null ? '' : ' · akurasi ±${checkout.deliveryLocation!.accuracy!.round()} m'}',
                        style: text.bodySmall?.copyWith(color: p.brandText),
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
                ],
              ),
            ),
            if (shipping.isConfigured && shipping.hasMappedCouriers) ...[
              const SizedBox(height: 12),
              _Section(
                icon: Icons.explore_outlined,
                title: 'Tujuan & Ongkir Otomatis',
                error: shippingError,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _destinationSearch,
                      onChanged: shipping.searchDestinations,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Cari kecamatan atau kota tujuan',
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
                    if (shipping.destination != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.brandSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.place_rounded,
                              size: 18,
                              color: p.brandText,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                shipping.destination!.label,
                                style: text.bodySmall?.copyWith(
                                  color: p.brandText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (shipping.isLoadingQuotes)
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
                      else if (shipping.quoteError != null)
                        Text(
                          shipping.quoteError!,
                          style: text.bodySmall?.copyWith(color: p.danger),
                        )
                      else ...[
                        for (final quote in shipping.quotes) ...[
                          OptionTile(
                            title: quote.label,
                            subtitle: [
                              if ((quote.description ?? '').trim().isNotEmpty)
                                quote.description!,
                              if ((quote.etd ?? '').trim().isNotEmpty)
                                'Estimasi ${quote.etd}',
                            ].join(' · '),
                            trailing: formatRupiah(quote.cost),
                            selected:
                                shipping.quote?.courierCode ==
                                    quote.courierCode &&
                                shipping.quote?.service == quote.service,
                            onTap: () => _selectQuote(quote),
                          ),
                          const SizedBox(height: 8),
                        ],
                        if (shipping.weightGram > 0)
                          Text(
                            'Berat total: ${shipping.weightGram} gram',
                            style: text.bodySmall?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                      ],
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            _Section(
              icon: Icons.local_shipping_outlined,
              title: 'Kurir Pengiriman',
              error: checkout.serverErrors['kurir_id'],
              child: Column(
                children: [
                  for (final courier in checkout.couriers) ...[
                    OptionTile(
                      title: courier.nama,
                      subtitle: courier.hasRajaOngkirCode
                          ? quoteMatchesCourier &&
                                    checkout.courier?.id == courier.id
                                ? '${selectedQuote.label} · estimasi ${selectedQuote.etd ?? '-'}'
                                : 'Pilih layanan ongkir otomatis di atas'
                          : null,
                      trailing: formatRupiah(
                        quoteMatchesCourier &&
                                checkout.courier?.id == courier.id
                            ? selectedQuote.cost
                            : courier.tarif,
                      ),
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
              ),
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 12),
            _Section(
              icon: Icons.receipt_long_outlined,
              title: 'Ringkasan Pesanan',
              child: Column(
                children: [
                  for (final item in cart.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              '${item.nama} · ${item.jumlah} ${item.satuanJual}',
                              style: text.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Divider(height: 20),
                  _SummaryRow('Subtotal produk', formatRupiah(cart.subtotal)),
                  const SizedBox(height: 6),
                  _SummaryRow('Ongkos kirim', formatRupiah(shippingCost)),
                  const SizedBox(height: 10),
                  _SummaryRow(
                    'Perkiraan total',
                    formatRupiah(cart.subtotal + shippingCost),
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
        !shipping.isConfigured ||
        checkout.courier?.hasRajaOngkirCode != true ||
        (shipping.destination != null && quoteMatchesCourier);
    final canSubmit =
        cart.hasLoaded &&
        !cart.isEmpty &&
        !checkout.isLoadingOptions &&
        !shipping.isLoadingStatus &&
        !shipping.isLoadingQuotes &&
        checkout.courier != null &&
        checkout.payment != null &&
        quoteReady;

    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: body,
      bottomNavigationBar: canSubmit
          ? Container(
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: PrimaryButton(
                    label: 'Buat Pesanan',
                    trailing: formatRupiah(cart.subtotal + shippingCost),
                    loading: checkout.isSubmitting,
                    onPressed: _submit,
                  ),
                ),
              ),
            )
          : null,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: p.brandText),
              const SizedBox(width: 8),
              Text(title, style: text.titleSmall),
            ],
          ),
          const SizedBox(height: 12),
          child,
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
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

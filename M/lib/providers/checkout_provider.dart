import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/cache/hive_service.dart';
import '../core/utils/formatters.dart';
import '../models/courier.dart';
import '../models/delivery_location.dart';
import '../models/order.dart';
import '../models/payment_method.dart';
import '../services/address_store.dart';
import '../services/api_service.dart';
import 'auth_provider.dart';
import 'cart_provider.dart';
import 'order_provider.dart';

/// Status draft checkout offline sesuai PRD.
enum CheckoutDraftStatus {
  none,
  draftTersimpan,
  menungguKoneksi,
  menungguPemeriksaanUlang,
  menungguKonfirmasi,
  berhasil,
  gagal,
  dibatalkan,
}

/// State dan aksi halaman checkout. Navigasi dan snackbar tetap di widget.
class CheckoutProvider extends ChangeNotifier {
  CheckoutProvider(this._cart, this._auth, this._orders);

  final CartProvider _cart;
  final AuthProvider _auth;
  final OrderProvider _orders;

  List<Courier> _couriers = const [];
  List<PaymentMethod> _payments = const [];
  Courier? _courier;
  PaymentMethod? _payment;
  DeliveryLocation? _deliveryLocation;
  DateTime _deliveryDate = DateTime.now();
  bool _loadingOptions = true;
  bool _submitting = false;
  bool _disposed = false;
  String? _optionsError;
  String? _idempotencyKey;
  String? _conflictMessage;
  String? _generalError;
  Map<String, String> _serverErrors = const {};
  CheckoutDraftStatus _draftStatus = CheckoutDraftStatus.none;

  CheckoutDraftStatus get draftStatus => _draftStatus;

  Future<void> saveDraft({
    required String nama,
    required String telepon,
    required String alamat,
    required String catatan,
  }) async {
    final key = _idempotencyKey ??= _newKey();
    _draftStatus = CheckoutDraftStatus.draftTersimpan;
    await HiveCacheService.instance.setCheckoutDraft(
      {
        'nama': nama,
        'telepon': telepon,
        'alamat': alamat,
        'catatan': catatan,
        'idempotency_key': key,
        'status': _draftStatus.name,
        'saved_at': DateTime.now().toIso8601String(),
      },
      userId: _auth.userId,
    );
    _notify();
  }

  Map<String, dynamic>? loadDraft() {
    final draft = HiveCacheService.instance.getCheckoutDraft(
      userId: _auth.userId,
    );
    if (draft != null) {
      final key = draft['idempotency_key']?.toString();
      if (key != null && key.isNotEmpty) {
        _idempotencyKey = key;
      }
      _draftStatus = CheckoutDraftStatus.menungguPemeriksaanUlang;
    }
    return draft;
  }

  Future<void> clearDraft({bool cancelled = false}) async {
    _draftStatus = cancelled
        ? CheckoutDraftStatus.dibatalkan
        : CheckoutDraftStatus.none;
    _idempotencyKey = null;
    await HiveCacheService.instance.clearCheckoutDraft(userId: _auth.userId);
    _notify();
  }

  List<Courier> get couriers => _couriers;
  List<PaymentMethod> get payments => _payments;
  Courier? get courier => _courier;
  PaymentMethod? get payment => _payment;
  DeliveryLocation? get deliveryLocation => _deliveryLocation;
  DateTime get deliveryDate => _deliveryDate;
  bool get isLoadingOptions => _loadingOptions;
  bool get isSubmitting => _submitting;
  String? get optionsError => _optionsError;
  String? get conflictMessage => _conflictMessage;
  String? get generalError => _generalError;
  Map<String, String> get serverErrors => _serverErrors;

  Future<void> loadOptions() async {
    _loadingOptions = true;
    _optionsError = null;
    _notify();
    try {
      final results = await Future.wait<Object>([
        ApiService.getCouriers(),
        ApiService.getPaymentMethods(),
      ]);
      if (_disposed) return;
      final couriers = (results[0] as List<Courier>)
          .where((c) => c.aktif)
          .toList();
      final payments = (results[1] as List<PaymentMethod>)
          .where((m) => m.aktif)
          .toList();
      _couriers = couriers;
      _payments = payments;
      _courier = _keep(couriers, _courier?.id, (c) => c.id);
      _payment = _keep(payments, _payment?.id, (m) => m.id);
      if (couriers.isEmpty) {
        _optionsError = 'Belum ada kurir yang aktif. Hubungi toko.';
      } else if (payments.isEmpty) {
        _optionsError = 'Belum ada metode pembayaran yang aktif. Hubungi toko.';
      }
    } on ApiException catch (e) {
      if (_disposed) return;
      _optionsError = e.message;
    } catch (_) {
      if (_disposed) return;
      _optionsError = 'Pilihan pengiriman belum dapat dimuat.';
    } finally {
      if (!_disposed) {
        _loadingOptions = false;
        _notify();
      }
    }
  }

  void selectCourier(Courier courier) {
    _courier = courier;
    _serverErrors = {..._serverErrors}..remove('kurir_id');
    _notify();
  }

  void selectPayment(PaymentMethod payment) {
    _payment = payment;
    _serverErrors = {..._serverErrors}..remove('payment_method_id');
    _notify();
  }

  void setDeliveryLocation(DeliveryLocation location) {
    _deliveryLocation = location;
    _serverErrors = {..._serverErrors}
      ..remove('latitude')
      ..remove('longitude')
      ..remove('accuracy')
      ..remove('alamat_penerima');
    _notify();
  }

  void setDeliveryDate(DateTime date) {
    _deliveryDate = date;
    _serverErrors = {..._serverErrors}..remove('tanggal_antar');
    _notify();
  }

  void clearFieldError(String key) {
    if (!_serverErrors.containsKey(key)) return;
    _serverErrors = {..._serverErrors}..remove(key);
    _notify();
  }

  void clearShippingErrors() {
    if (!_serverErrors.keys.any((key) => key.startsWith('shipping.'))) {
      return;
    }
    _serverErrors = {..._serverErrors}
      ..removeWhere((key, _) => key.startsWith('shipping.'));
    _notify();
  }

  void clearConflict() {
    if (_conflictMessage == null) return;
    _conflictMessage = null;
    _notify();
  }

  Future<OrderModel?> submit({
    required String recipient,
    required String address,
    required DeliveryLocation location,
    required Courier courier,
    required PaymentMethod payment,
    Map<String, dynamic>? shipping,
    int? destinationId,
    String? destinationLabel,
  }) async {
    if (_submitting) return null;

    final selected = _cart.selectedItems;
    if (selected.isEmpty) {
      _generalError =
          'Pilih minimal satu produk di keranjang sebelum checkout.';
      _notify();
      return null;
    }

    _submitting = true;
    _serverErrors = const {};
    _conflictMessage = null;
    _generalError = null;
    _notify();

    final key = _idempotencyKey ??= _newKey();

    try {
      final response = await ApiService.checkout({
        'nama_penerima': recipient,
        'alamat_penerima': address,
        'latitude': location.latitude,
        'longitude': location.longitude,
        if (location.accuracy != null) 'accuracy': location.accuracy,
        'kurir_id': courier.id,
        'payment_method_id': payment.id,
        'tanggal_antar': toApiDate(_deliveryDate),
        'items': [
          for (final item in selected)
            {'product_id': item.produkId, 'quantity': item.jumlah},
        ],
        'shipping': ?shipping,
      }, idempotencyKey: key);

      final data = response['data'];
      if (data is! Map) {
        throw const FormatException('Respons pesanan tidak dikenali.');
      }
      final order = OrderModel.fromJson(Map<String, dynamic>.from(data));
      await clearDraft();
      _courier = null;
      _payment = null;
      _deliveryLocation = null;
      _serverErrors = const {};
      _conflictMessage = null;
      _generalError = null;
      _orders.upsert(order);
      unawaited(_orders.loadOrders());
      unawaited(
        AddressStore.save(
          _auth.userId,
          SavedAddress(
            name: recipient,
            address: address,
            latitude: location.latitude,
            longitude: location.longitude,
            accuracy: location.accuracy,
            village: location.village,
            district: location.district,
            city: location.city,
            province: location.province,
            postalCode: location.postalCode,
            destinationId: destinationId,
            destinationLabel: destinationLabel,
          ),
        ),
      );
      await _cart.loadCart(force: true);
      return order;
    } on ApiException catch (e) {
      if (_disposed) return null;
      if (e.statusCode == 422) {
        _idempotencyKey = null;
        _serverErrors = e.fieldErrors;
        _generalError = _validationSummary(e);
      } else if (e.statusCode == 409) {
        _idempotencyKey = null;
        _conflictMessage = e.message;
        unawaited(_cart.loadCart(force: true));
      } else {
        _generalError = e.message;
      }
      return null;
    } on FormatException {
      if (_disposed) return null;
      unawaited(_cart.loadCart(force: true));
      _generalError =
          'Pesanan kemungkinan sudah dibuat, tetapi rinciannya belum terbaca. '
          'Periksa tab Pesanan sebelum mencoba lagi.';
      return null;
    } catch (_) {
      if (_disposed) return null;
      _generalError = 'Pesanan belum dapat dikirim. Silakan coba lagi.';
      return null;
    } finally {
      if (!_disposed) {
        _submitting = false;
        _notify();
      }
    }
  }

  String? _validationSummary(ApiException error) {
    const displayedFields = {
      'nama_penerima',
      'alamat_penerima',
      'latitude',
      'longitude',
      'accuracy',
      'tanggal_antar',
      'kurir_id',
      'payment_method_id',
      'shipping.destination_id',
      'shipping.courier_code',
      'shipping.service',
    };
    final otherErrors = error.fieldErrors.entries
        .where((entry) => !displayedFields.contains(entry.key))
        .map((entry) => entry.value.trim())
        .where((message) => message.isNotEmpty)
        .toSet()
        .toList();
    if (otherErrors.isNotEmpty) return otherErrors.join('\n');
    return error.fieldErrors.isEmpty ? error.message : null;
  }

  T? _keep<T>(List<T> list, int? id, int Function(T) idOf) {
    if (list.isEmpty) return null;
    if (id != null) {
      for (final item in list) {
        if (idOf(item) == id) return item;
      }
    }
    return list.first;
  }

  String _newKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(12, (_) => random.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return 'tm-${DateTime.now().microsecondsSinceEpoch}-$hex';
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

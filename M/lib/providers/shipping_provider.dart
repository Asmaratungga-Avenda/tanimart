import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/courier.dart';
import '../models/shipping_destination.dart';
import '../models/shipping_quote.dart';
import '../services/api_service.dart';

/// State pencarian tujuan dan perhitungan ongkir RajaOngkir.
///
/// Provider ini bersifat page-scoped agar data pencarian tidak bocor antar
/// halaman checkout.
class ShippingProvider extends ChangeNotifier {
  ShippingProvider({this.searchDebounce = const Duration(milliseconds: 600)});

  final Duration searchDebounce;

  List<Courier> _couriers = const [];
  List<ShippingDestination> _destinations = const [];
  List<ShippingQuote> _quotes = const [];
  ShippingDestination? _destination;
  ShippingQuote? _quote;
  String _query = '';
  String? _statusError;
  String? _searchError;
  String? _quoteError;
  String? _quotesCourierCode;
  int _weightGram = 0;
  bool _isConfigured = false;
  bool _isLoadingStatus = false;
  bool _isSearching = false;
  bool _isLoadingQuotes = false;
  bool _disposed = false;
  Timer? _debounce;
  int _searchSeq = 0;
  int _quoteSeq = 0;

  List<Courier> get couriers => _couriers;
  List<ShippingDestination> get destinations => _destinations;
  List<ShippingQuote> get quotes => _quotes;
  ShippingDestination? get destination => _destination;
  ShippingQuote? get quote => _quote;
  String get query => _query;
  String? get statusError => _statusError;
  String? get searchError => _searchError;
  String? get quoteError => _quoteError;
  String? get quotesCourierCode => _quotesCourierCode;
  int get weightGram => _weightGram;
  bool get isConfigured => _isConfigured;
  bool get isLoadingStatus => _isLoadingStatus;
  bool get isSearching => _isSearching;
  bool get isLoadingQuotes => _isLoadingQuotes;

  bool get hasMappedCouriers => _couriers.any((c) => c.hasRajaOngkirCode);

  Future<void> loadStatus() async {
    _isLoadingStatus = true;
    _statusError = null;
    _notify();
    try {
      final status = await ApiService.getShippingStatus();
      if (_disposed) return;
      _isConfigured = status.configured;
      _couriers = status.couriers;
    } on ApiException catch (e) {
      if (_disposed) return;
      _isConfigured = false;
      _couriers = const [];
      _statusError = e.message;
    } catch (_) {
      if (_disposed) return;
      _isConfigured = false;
      _couriers = const [];
      _statusError = 'Layanan pengiriman belum dapat diperiksa.';
    } finally {
      if (!_disposed) {
        _isLoadingStatus = false;
        _notify();
      }
    }
  }

  void searchDestinations(String query) {
    _debounce?.cancel();
    _query = query.trim();
    final seq = ++_searchSeq;

    if (_query.length < 3) {
      _destinations = const [];
      _searchError = null;
      _isSearching = false;
      _notify();
      return;
    }

    _isSearching = true;
    _searchError = null;
    _notify();
    _debounce = Timer(searchDebounce, () => _runSearch(_query, seq));
  }

  Future<void> _runSearch(String query, int seq) async {
    try {
      final results = await ApiService.searchShippingDestinations(query);
      if (_disposed || seq != _searchSeq || query != _query) return;
      _destinations = results;
      _isSearching = false;
      _searchError = results.isEmpty
          ? 'Tujuan tidak ditemukan. Coba kata kunci lain.'
          : null;
      _notify();
    } on ApiException catch (e) {
      if (_disposed || seq != _searchSeq) return;
      _destinations = const [];
      _isSearching = false;
      _searchError = e.message;
      _notify();
    } catch (_) {
      if (_disposed || seq != _searchSeq) return;
      _destinations = const [];
      _isSearching = false;
      _searchError = 'Tujuan pengiriman belum dapat dicari.';
      _notify();
    }
  }

  void selectDestination(ShippingDestination destination) {
    _debounce?.cancel();
    _searchSeq++;
    _quoteSeq++;
    _isSearching = false;
    _isLoadingQuotes = false;
    _destination = destination;
    _query = destination.label;
    _destinations = const [];
    _searchError = null;
    _quote = null;
    _quotes = const [];
    _quoteError = null;
    _quotesCourierCode = null;
    _weightGram = 0;
    _notify();
  }

  void clearDestination() {
    _debounce?.cancel();
    _searchSeq++;
    _quoteSeq++;
    _isSearching = false;
    _isLoadingQuotes = false;
    _destination = null;
    _query = '';
    _destinations = const [];
    _searchError = null;
    _quote = null;
    _quotes = const [];
    _quoteError = null;
    _quotesCourierCode = null;
    _weightGram = 0;
    _notify();
  }

  /// Membatalkan tarif lama tanpa menghapus tujuan. Dipakai saat kurir atau
  /// isi keranjang berubah agar tarif kedaluwarsa tidak tampil sebagai tarif
  /// terbaru.
  void invalidateQuotes() {
    _quoteSeq++;
    _isLoadingQuotes = false;
    _quote = null;
    _quotes = const [];
    _quoteError = null;
    _quotesCourierCode = null;
    _weightGram = 0;
    _notify();
  }

  Future<void> loadQuotes({
    required List<Map<String, dynamic>> items,
    required List<String> couriers,
  }) async {
    final destination = _destination;
    if (destination == null) return;

    final seq = ++_quoteSeq;
    final previous = _quote;
    _isLoadingQuotes = true;
    _quoteError = null;
    _quote = null;
    _quotes = const [];
    _quotesCourierCode = couriers.length == 1
        ? couriers.single.trim().toLowerCase()
        : null;
    _weightGram = 0;
    _notify();

    try {
      final result = await ApiService.getShippingQuotes(
        destinationId: destination.id,
        items: items,
        couriers: couriers,
      );
      if (_disposed || seq != _quoteSeq) return;
      _quotes = result.services;
      _weightGram = result.weightGram;
      _quote = null;
      if (previous != null) {
        for (final candidate in result.services) {
          if (candidate.courierCode == previous.courierCode &&
              candidate.service == previous.service) {
            _quote = candidate;
            break;
          }
        }
      }
      _quoteError = result.services.isEmpty
          ? 'Tidak ada layanan pengiriman untuk tujuan ini.'
          : null;
    } on ApiException catch (e) {
      if (_disposed || seq != _quoteSeq) return;
      _quotes = const [];
      _quote = null;
      _quoteError = e.message;
    } catch (_) {
      if (_disposed || seq != _quoteSeq) return;
      _quotes = const [];
      _quote = null;
      _quoteError = 'Ongkos kirim belum dapat dihitung.';
    } finally {
      if (!_disposed && seq == _quoteSeq) {
        _isLoadingQuotes = false;
        _notify();
      }
    }
  }

  /// Memuat layanan hanya untuk satu kurir terpilih. Daftar layanan kurir lain
  /// selalu dibuang lebih dulu agar tarif kedaluwarsa tidak tercampur.
  Future<void> loadQuotesForCourier({
    required String courierCode,
    required List<Map<String, dynamic>> items,
  }) async {
    final destination = _destination;
    final code = courierCode.trim().toLowerCase();
    if (destination == null || code.isEmpty) return;

    final seq = ++_quoteSeq;
    _isLoadingQuotes = true;
    _quoteError = null;
    _quote = null;
    _quotes = const [];
    _quotesCourierCode = code;
    _weightGram = 0;
    _notify();

    try {
      final result = await ApiService.getShippingQuotes(
        destinationId: destination.id,
        items: items,
        couriers: [code],
      );
      if (_disposed || seq != _quoteSeq) return;
      _quotes = result.services
          .where((candidate) => candidate.courierCode == code)
          .toList(growable: false);
      _weightGram = result.weightGram;
      _quoteError = _quotes.isEmpty
          ? 'Tidak ada layanan pengiriman untuk kurir dan tujuan ini.'
          : null;
    } on ApiException catch (e) {
      if (_disposed || seq != _quoteSeq) return;
      _quotes = const [];
      _quote = null;
      _quoteError = e.message;
    } catch (_) {
      if (_disposed || seq != _quoteSeq) return;
      _quotes = const [];
      _quote = null;
      _quoteError = 'Ongkos kirim belum dapat dihitung.';
    } finally {
      if (!_disposed && seq == _quoteSeq) {
        _isLoadingQuotes = false;
        _notify();
      }
    }
  }

  void selectQuote(ShippingQuote quote) {
    _quote = quote;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }
}

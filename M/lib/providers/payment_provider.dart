import 'package:flutter/foundation.dart';

import '../models/payment_transaction.dart';
import '../services/api_service.dart';

class PaymentProvider extends ChangeNotifier {
  List<BankOption> _banks = const [];
  bool _configured = false;
  bool _loadingBanks = false;
  bool _loadingPayment = false;
  bool _starting = false;
  bool _refreshing = false;
  String? _errorMessage;
  int _activeOrderId = 0;
  PaymentTransactionModel? _payment;
  List<PaymentTransactionModel> _history = const [];

  int? _userId;
  int _generation = 0;
  int _paymentSeq = 0;
  bool _disposed = false;
  Future<void>? _banksFuture;
  Future<void>? _paymentFuture;
  int _paymentFutureOrderId = 0;

  List<BankOption> get banks => _banks;
  bool get isConfigured => _configured;
  bool get isLoadingBanks => _loadingBanks;
  bool get isLoadingPayment => _loadingPayment;
  bool get isStarting => _starting;
  bool get isRefreshing => _refreshing;
  String? get errorMessage => _errorMessage;
  PaymentTransactionModel? get payment => _payment;
  List<PaymentTransactionModel> get history => _history;

  /// Dipanggil saat pengguna berganti: seluruh state pembayaran akun lama
  /// dibuang dan request yang masih berjalan tidak lagi boleh menulis state.
  void bindUser(int? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _generation++;
    _paymentSeq++;
    _activeOrderId = 0;
    _banks = const [];
    _configured = false;
    _loadingBanks = false;
    _loadingPayment = false;
    _starting = false;
    _refreshing = false;
    _errorMessage = null;
    _payment = null;
    _history = const [];
    _banksFuture = null;
    _paymentFuture = null;
    _paymentFutureOrderId = 0;
  }

  Future<void> loadBanks() {
    final pending = _banksFuture;
    if (_loadingBanks && pending != null) return pending;
    final future = _performLoadBanks();
    _banksFuture = future;
    return future;
  }

  Future<void> _performLoadBanks() async {
    final generation = _generation;
    _loadingBanks = true;
    _errorMessage = null;
    _notify();
    try {
      final result = await ApiService.getMidtransBanks();
      if (_disposed || generation != _generation) return;
      _configured = result['configured'] == true;
      _banks = (result['banks'] as List<BankOption>)
          .where((bank) => bank.active)
          .toList();
    } on ApiException catch (e) {
      if (!_disposed && generation == _generation) {
        _errorMessage = e.message;
      }
    } catch (_) {
      if (!_disposed && generation == _generation) {
        _errorMessage = 'Daftar bank belum dapat dimuat.';
      }
    } finally {
      if (!_disposed && generation == _generation) {
        _loadingBanks = false;
        _banksFuture = null;
        _notify();
      }
    }
  }

  Future<void> loadPayment(int orderId) {
    final pending = _paymentFuture;
    if (_loadingPayment &&
        pending != null &&
        _paymentFutureOrderId == orderId) {
      return pending;
    }
    final future = _performLoadPayment(orderId);
    _paymentFuture = future;
    _paymentFutureOrderId = orderId;
    return future;
  }

  Future<void> _performLoadPayment(int orderId) async {
    final generation = _generation;
    final seq = ++_paymentSeq;
    if (_activeOrderId != orderId) {
      _payment = null;
      _history = const [];
    }
    _activeOrderId = orderId;
    _loadingPayment = true;
    _errorMessage = null;
    _notify();
    try {
      final result = await ApiService.getMidtransPayment(orderId);
      if (_disposed ||
          generation != _generation ||
          seq != _paymentSeq ||
          _activeOrderId != orderId) {
        return;
      }
      _payment = result['payment'] as PaymentTransactionModel?;
      _history = (result['history'] as List<PaymentTransactionModel>);
    } on ApiException catch (e) {
      if (!_disposed &&
          generation == _generation &&
          seq == _paymentSeq &&
          _activeOrderId == orderId) {
        _errorMessage = e.message;
      }
    } catch (_) {
      if (!_disposed &&
          generation == _generation &&
          seq == _paymentSeq &&
          _activeOrderId == orderId) {
        _errorMessage = 'Pembayaran belum dapat dimuat.';
      }
    } finally {
      if (!_disposed &&
          generation == _generation &&
          seq == _paymentSeq &&
          _activeOrderId == orderId) {
        _loadingPayment = false;
        _paymentFuture = null;
        _paymentFutureOrderId = 0;
        _notify();
      }
    }
  }

  Future<PaymentTransactionModel?> startPayment(
    int orderId,
    String bank,
  ) async {
    if (_starting) return null;
    final generation = _generation;
    if (_activeOrderId != orderId) {
      _payment = null;
      _history = const [];
      _activeOrderId = orderId;
    }
    _starting = true;
    _errorMessage = null;
    _notify();
    try {
      final payment = await ApiService.startMidtransPayment(orderId, bank);
      if (_disposed || generation != _generation) return null;
      _payment = payment;
      _history = [payment, ..._history.where((item) => item.id != payment.id)];
      return payment;
    } on ApiException catch (e) {
      if (!_disposed && generation == _generation) {
        _errorMessage = e.message;
      }
      return null;
    } catch (_) {
      if (!_disposed && generation == _generation) {
        _errorMessage = 'Transaksi pembayaran belum dapat dibuat.';
      }
      return null;
    } finally {
      if (!_disposed && generation == _generation) {
        _starting = false;
        _notify();
      }
    }
  }

  Future<PaymentTransactionModel?> refreshPayment(int orderId) async {
    if (_refreshing) return null;
    final generation = _generation;
    if (_activeOrderId != orderId) {
      _payment = null;
      _history = const [];
      _activeOrderId = orderId;
    }
    _refreshing = true;
    _errorMessage = null;
    _notify();
    try {
      final result = await ApiService.refreshMidtransPayment(orderId);
      if (_disposed || generation != _generation) return null;
      final payment = result['payment'] as PaymentTransactionModel?;
      _payment = payment;
      _history = (result['history'] as List<PaymentTransactionModel>);
      return payment;
    } on ApiException catch (e) {
      if (!_disposed && generation == _generation) {
        _errorMessage = e.message;
      }
      return null;
    } catch (_) {
      if (!_disposed && generation == _generation) {
        _errorMessage = 'Status pembayaran belum dapat diperbarui.';
      }
      return null;
    } finally {
      if (!_disposed && generation == _generation) {
        _refreshing = false;
        _notify();
      }
    }
  }

  void clearForOrder(int orderId) {
    final changed =
        _activeOrderId != orderId ||
        _payment != null ||
        _history.isNotEmpty ||
        _errorMessage != null ||
        _loadingPayment ||
        _paymentFuture != null;
    _paymentSeq++;
    _paymentFuture = null;
    _activeOrderId = orderId;
    _payment = null;
    _history = const [];
    _errorMessage = null;
    _loadingPayment = false;
    if (changed) _notify();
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

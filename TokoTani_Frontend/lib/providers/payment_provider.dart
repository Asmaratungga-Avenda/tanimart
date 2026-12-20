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

  List<BankOption> get banks => _banks;
  bool get isConfigured => _configured;
  bool get isLoadingBanks => _loadingBanks;
  bool get isLoadingPayment => _loadingPayment;
  bool get isStarting => _starting;
  bool get isRefreshing => _refreshing;
  String? get errorMessage => _errorMessage;
  PaymentTransactionModel? get payment => _payment;
  List<PaymentTransactionModel> get history => _history;

  Future<void> loadBanks() async {
    _loadingBanks = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final result = await ApiService.getMidtransBanks();
      _configured = result['configured'] == true;
      _banks = (result['banks'] as List<BankOption>)
          .where((bank) => bank.active)
          .toList();
    } on ApiException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Daftar bank belum dapat dimuat.';
    } finally {
      _loadingBanks = false;
      notifyListeners();
    }
  }

  Future<void> loadPayment(int orderId) async {
    if (_loadingPayment && _activeOrderId == orderId) return;
    _activeOrderId = orderId;
    _loadingPayment = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final result = await ApiService.getMidtransPayment(orderId);
      if (_activeOrderId != orderId) return;
      _payment = result['payment'] as PaymentTransactionModel?;
      _history = (result['history'] as List<PaymentTransactionModel>);
    } on ApiException catch (e) {
      if (_activeOrderId == orderId) _errorMessage = e.message;
    } catch (_) {
      if (_activeOrderId == orderId) {
        _errorMessage = 'Pembayaran belum dapat dimuat.';
      }
    } finally {
      if (_activeOrderId == orderId) {
        _loadingPayment = false;
        notifyListeners();
      }
    }
  }

  Future<PaymentTransactionModel?> startPayment(
    int orderId,
    String bank,
  ) async {
    if (_starting) return null;
    _starting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final payment = await ApiService.startMidtransPayment(orderId, bank);
      _payment = payment;
      _history = [payment, ..._history.where((item) => item.id != payment.id)];
      return payment;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Transaksi pembayaran belum dapat dibuat.';
      return null;
    } finally {
      _starting = false;
      notifyListeners();
    }
  }

  Future<PaymentTransactionModel?> refreshPayment(int orderId) async {
    if (_refreshing) return null;
    _refreshing = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final result = await ApiService.refreshMidtransPayment(orderId);
      final payment = result['payment'] as PaymentTransactionModel?;
      _payment = payment;
      _history = (result['history'] as List<PaymentTransactionModel>);
      return payment;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (_) {
      _errorMessage = 'Status pembayaran belum dapat diperbarui.';
      return null;
    } finally {
      _refreshing = false;
      notifyListeners();
    }
  }

  void clearForOrder(int orderId) {
    if (_activeOrderId == orderId) return;
    _activeOrderId = orderId;
    _payment = null;
    _history = const [];
    _errorMessage = null;
    notifyListeners();
  }
}

import 'package:flutter/foundation.dart';

import '../services/address_store.dart';
import '../services/api_service.dart';

/// Buku alamat pelanggan. Data utama berasal dari server; alamat default
/// disimpan juga di perangkat agar checkout dapat terisi tanpa mengetik ulang.
class AddressProvider extends ChangeNotifier {
  List<SavedAddress> _addresses = const [];
  SavedAddress? _cachedDefault;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  int? _userId;
  int _loadSeq = 0;
  bool _disposed = false;

  List<SavedAddress> get addresses => _addresses;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  bool get isEmpty => _addresses.isEmpty;

  SavedAddress? get defaultAddress {
    for (final address in _addresses) {
      if (address.isDefault) return address;
    }
    if (_addresses.isNotEmpty) return _addresses.first;
    return _cachedDefault;
  }

  void bindUser(int? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _loadSeq++;
    _addresses = const [];
    _cachedDefault = null;
    _isLoading = false;
    _isSaving = false;
    _hasLoaded = false;
    _errorMessage = null;
  }

  SavedAddress? _pickDefault(List<SavedAddress> list) {
    for (final address in list) {
      if (address.isDefault) return address;
    }
    return list.isEmpty ? null : list.first;
  }

  Future<void> _cacheDefault(SavedAddress? address) async {
    _cachedDefault = address;
    if (address != null) {
      await AddressStore.save(_userId, address);
    } else {
      await AddressStore.clear(_userId);
    }
  }

  /// Memuat daftar alamat dari server. Bila gagal, alamat default lokal tetap
  /// tersedia sebagai fallback.
  Future<void> load({bool force = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !force) return;
    final seq = ++_loadSeq;
    _isLoading = true;
    _errorMessage = null;
    _notify();
    try {
      final list = await ApiService.getAddresses();
      if (_disposed || seq != _loadSeq) return;
      _addresses = list;
      _hasLoaded = true;
      await _cacheDefault(_pickDefault(list));
    } on ApiException catch (e) {
      if (_disposed || seq != _loadSeq) return;
      _errorMessage = e.message;
      final cached = await AddressStore.load(_userId);
      if (_disposed || seq != _loadSeq) return;
      _cachedDefault = cached;
      if (cached != null) _addresses = [cached];
    } catch (_) {
      if (_disposed || seq != _loadSeq) return;
      _errorMessage = 'Daftar alamat belum dapat dimuat. Silakan coba lagi.';
      final cached = await AddressStore.load(_userId);
      if (_disposed || seq != _loadSeq) return;
      _cachedDefault = cached;
      if (cached != null) _addresses = [cached];
    } finally {
      if (!_disposed && seq == _loadSeq) {
        _isLoading = false;
        _notify();
      }
    }
  }

  Future<void> loadIfNeeded() {
    if (_hasLoaded) return Future<void>.value();
    return load();
  }

  /// Dipakai checkout saat cache lokal belum berisi alamat default.
  Future<SavedAddress?> fetchDefaultForCheckout() async {
    try {
      final list = await ApiService.getAddresses();
      if (_disposed) return null;
      _addresses = list;
      _hasLoaded = true;
      _errorMessage = null;
      final def = _pickDefault(list);
      await _cacheDefault(def);
      _notify();
      return def;
    } catch (_) {
      final cached = await AddressStore.load(_userId);
      if (_disposed) return cached;
      _cachedDefault = cached;
      return cached;
    }
  }

  Future<void> _reloadAfterMutation() async {
    final list = await ApiService.getAddresses();
    _addresses = list;
    _hasLoaded = true;
    _errorMessage = null;
    await _cacheDefault(_pickDefault(list));
  }

  Future<String?> addAddress(SavedAddress address) async {
    if (_isSaving) return null;
    _isSaving = true;
    _errorMessage = null;
    _notify();
    try {
      await ApiService.createAddress(address);
      await _reloadAfterMutation();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Alamat belum dapat disimpan. Silakan coba lagi.';
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  Future<String?> updateAddress(int id, SavedAddress address) async {
    if (_isSaving) return null;
    _isSaving = true;
    _errorMessage = null;
    _notify();
    try {
      await ApiService.updateAddress(id, address);
      await _reloadAfterMutation();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Alamat belum dapat diperbarui. Silakan coba lagi.';
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  Future<String?> setDefaultAddress(int id) async {
    if (_isSaving) return null;
    _isSaving = true;
    _errorMessage = null;
    _notify();
    try {
      await ApiService.setDefaultAddress(id);
      await _reloadAfterMutation();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Alamat utama belum dapat diubah. Silakan coba lagi.';
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  Future<String?> deleteAddress(int id) async {
    if (_isSaving) return null;
    _isSaving = true;
    _errorMessage = null;
    _notify();
    try {
      await ApiService.deleteAddress(id);
      await _reloadAfterMutation();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Alamat belum dapat dihapus. Silakan coba lagi.';
    } finally {
      _isSaving = false;
      _notify();
    }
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

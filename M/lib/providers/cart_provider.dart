import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/cart_item.dart';
import '../services/api_service.dart';

/// State keranjang. Isi dan subtotal selalu berasal dari server.
///
/// Muat ulang (`isLoading`) dipisah dari aksi per-baris (`isItemBusy`,
/// `isAdding`) sehingga daftar tidak berganti spinner setiap kali jumlah diubah.
class CartProvider extends ChangeNotifier {
  List<CartItem> _items = const [];
  int _subtotal = 0;
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isClearing = false;
  String? _errorMessage;
  int _loadSeq = 0;
  int? _userId;
  DateTime? _lastLoaded;
  Future<void>? _loadFuture;

  final Set<int> _busyItemIds = <int>{};
  final Set<int> _addingProductIds = <int>{};

  /// Baris keranjang yang dicentang pengguna untuk dibeli. Baris tidak
  /// terpilih tetap tersimpan di keranjang dan tidak ikut checkout.
  final Set<int> _selectedIds = <int>{};

  /// Baris yang sudah pernah dimuat, agar baris baru otomatis terpilih
  /// sementara pilihan manual pengguna tidak berubah saat data dimuat ulang.
  final Set<int> _knownIds = <int>{};

  List<CartItem> get items => _items;
  int get subtotal => _subtotal;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get isClearing => _isClearing;
  String? get errorMessage => _errorMessage;
  bool get isEmpty => _items.isEmpty;

  /// Jumlah baris produk di keranjang (untuk lencana).
  int get badgeCount => _items.length;

  /// Baris terpilih yang masih tersedia. Produk kehabisan stok tidak bisa
  /// dipilih karena backend akan menolaknya saat checkout.
  List<CartItem> get selectedItems => [
    for (final item in _items)
      if (!item.isOutOfStock && _selectedIds.contains(item.id)) item,
  ];

  bool isSelected(int cartId) => _selectedIds.contains(cartId);

  int get selectedCount => selectedItems.length;

  int get selectedQuantity =>
      selectedItems.fold(0, (total, item) => total + item.jumlah);

  int get selectedSubtotal =>
      selectedItems.fold(0, (total, item) => total + item.subtotal);

  bool get hasSelection => selectedCount > 0;

  bool get hasSelectableItems => _items.any((item) => !item.isOutOfStock);

  bool get isAllSelected {
    final selectable = _items.where((item) => !item.isOutOfStock);
    return selectable.isNotEmpty &&
        selectable.every((item) => _selectedIds.contains(item.id));
  }

  /// True ketika sebagian (tidak semua) produk yang tersedia dipilih.
  bool get isPartiallySelected => hasSelection && !isAllSelected;

  void toggleSelection(int cartId) {
    final item = _items.where((row) => row.id == cartId).firstOrNull;
    if (item == null || item.isOutOfStock) return;
    if (!_selectedIds.remove(cartId)) _selectedIds.add(cartId);
    notifyListeners();
  }

  void selectAll() {
    _selectedIds
      ..clear()
      ..addAll(_items.where((item) => !item.isOutOfStock).map((item) => item.id));
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedIds.isEmpty) return;
    _selectedIds.clear();
    notifyListeners();
  }

  /// Menyelaraskan pilihan dengan daftar terbaru dari server: baris yang
  /// hilang dibuang, baris baru otomatis terpilih, pilihan lama dipertahankan.
  void _syncSelection(List<CartItem> items) {
    final ids = items.map((item) => item.id).toSet();
    _selectedIds.retainWhere(ids.contains);
    for (final item in items) {
      if (_knownIds.add(item.id) && !item.isOutOfStock) {
        _selectedIds.add(item.id);
      }
    }
    _knownIds.removeWhere((id) => !ids.contains(id));
  }

  bool isItemBusy(int cartId) => _busyItemIds.contains(cartId);
  bool isAdding(int productId) => _addingProductIds.contains(productId);
  bool get isMutating =>
      _busyItemIds.isNotEmpty || _addingProductIds.isNotEmpty || _isClearing;

  /// Dipanggil saat pengguna berganti: data akun lama tidak boleh tersisa.
  void bindUser(int? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _loadSeq++;
    _items = const [];
    _subtotal = 0;
    _isLoading = false;
    _hasLoaded = false;
    _isClearing = false;
    _errorMessage = null;
    _lastLoaded = null;
    _loadFuture = null;
    _busyItemIds.clear();
    _addingProductIds.clear();
    _selectedIds.clear();
    _knownIds.clear();
  }

  /// Memuat ulang hanya bila data sudah lebih tua dari [maxAge].
  Future<void> loadIfStale({Duration maxAge = const Duration(seconds: 20)}) {
    if (_isLoading) return Future<void>.value();
    final last = _lastLoaded;
    if (last != null && DateTime.now().difference(last) < maxAge) {
      return Future<void>.value();
    }
    return loadCart();
  }

  /// Memuat ulang keranjang. Request paralel digabung agar tidak duplikat;
  /// [force] memulai request baru setelah mutasi keranjang.
  Future<void> loadCart({bool force = false}) {
    if (!force) {
      final pending = _loadFuture;
      if (pending != null) return pending;
    }
    final future = _fetchCart();
    _loadFuture = future;
    unawaited(
      future.whenComplete(() {
        if (identical(_loadFuture, future)) _loadFuture = null;
      }),
    );
    return future;
  }

  Future<void> _fetchCart() async {
    final seq = ++_loadSeq;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final result = await ApiService.getCart();
      if (seq != _loadSeq) return;
      _items = result.items;
      _subtotal = result.subtotal;
      _syncSelection(result.items);
      _hasLoaded = true;
      _lastLoaded = DateTime.now();
    } on ApiException catch (e) {
      if (seq != _loadSeq) return;
      _errorMessage = e.message;
    } catch (_) {
      if (seq != _loadSeq) return;
      _errorMessage = 'Keranjang belum dapat dimuat. Silakan coba lagi.';
    } finally {
      if (seq == _loadSeq) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Mengembalikan null bila berhasil, atau pesan galat dari server.
  Future<String?> addItem(int productId, int quantity) async {
    if (_addingProductIds.contains(productId)) {
      return 'Produk sedang ditambahkan, mohon tunggu.';
    }
    _addingProductIds.add(productId);
    notifyListeners();
    try {
      await ApiService.addCart(productId, quantity);
      await loadCart(force: true);
      // Produk yang baru ditambahkan (termasuk lewat Beli Sekarang) dipilih
      // agar langsung ikut checkout tanpa pengguna harus mencentangnya lagi.
      _selectedIds.addAll(
        _items
            .where((item) => item.produkId == productId && !item.isOutOfStock)
            .map((item) => item.id),
      );
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Produk belum dapat ditambahkan. Silakan coba lagi.';
    } finally {
      _addingProductIds.remove(productId);
      notifyListeners();
    }
  }

  Future<String?> updateItem(int cartId, int quantity) async {
    if (_busyItemIds.contains(cartId)) return null;
    _busyItemIds.add(cartId);
    notifyListeners();
    try {
      await ApiService.updateCart(cartId, quantity);
      await loadCart(force: true);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Jumlah belum dapat diubah. Silakan coba lagi.';
    } finally {
      _busyItemIds.remove(cartId);
      notifyListeners();
    }
  }

  Future<String?> removeItem(int cartId) async {
    if (_busyItemIds.contains(cartId)) return null;
    _busyItemIds.add(cartId);
    notifyListeners();
    try {
      await ApiService.deleteCart(cartId);
      await loadCart(force: true);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Produk belum dapat dihapus. Silakan coba lagi.';
    } finally {
      _busyItemIds.remove(cartId);
      notifyListeners();
    }
  }

  Future<String?> clearCart() async {
    if (_isClearing) return null;
    _isClearing = true;
    notifyListeners();
    try {
      await ApiService.clearCart();
      await loadCart(force: true);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Keranjang belum dapat dikosongkan. Silakan coba lagi.';
    } finally {
      _isClearing = false;
      notifyListeners();
    }
  }
}

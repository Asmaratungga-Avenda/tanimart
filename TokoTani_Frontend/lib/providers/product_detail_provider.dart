import 'package:flutter/foundation.dart';

import '../models/product.dart';
import '../services/api_service.dart';
import 'product_provider.dart';

/// State halaman detail produk: data segar, kuantitas, dan status aksi.
class ProductDetailProvider extends ChangeNotifier {
  ProductDetailProvider(this.productId, this._catalog, [this._product]);

  final int productId;
  final ProductProvider _catalog;

  Product? _product;
  String? _error;
  String? _refreshWarning;
  bool _isLoading = false;
  bool _isBuying = false;
  bool _disposed = false;
  int _quantity = 1;

  Product? get product => _product;
  String? get error => _error;
  String? get refreshWarning => _refreshWarning;
  bool get isLoading => _isLoading;
  bool get isBuying => _isBuying;
  int get quantity => _quantity;

  Future<void> load() async {
    final hadData = _product != null;
    _isLoading = !hadData;
    _error = null;
    _refreshWarning = null;
    _notify();

    try {
      final fresh = await ApiService.getProduct(productId);
      if (_disposed) return;
      _catalog.applyFresh(fresh);
      _product = fresh;
      _quantity = fresh.stok > 0 ? _quantity.clamp(1, fresh.stok).toInt() : 1;
    } on ApiException catch (e) {
      if (_disposed) return;
      if (hadData) {
        _refreshWarning = 'Stok terbaru belum dapat dimuat: ${e.message}';
      } else {
        _error = e.message;
      }
    } catch (_) {
      if (_disposed) return;
      const message = 'Produk belum dapat dimuat. Silakan coba lagi.';
      if (hadData) {
        _refreshWarning = message;
      } else {
        _error = message;
      }
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _notify();
      }
    }
  }

  void setQuantity(int value) {
    final stock = _product?.stok ?? 1;
    _quantity = value.clamp(1, stock < 1 ? 1 : stock).toInt();
    _notify();
  }

  void setBuying(bool value) {
    if (_isBuying == value) return;
    _isBuying = value;
    _notify();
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

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/cache/hive_service.dart';
import '../models/order.dart';
import '../models/order_documentation.dart';
import '../models/photo_upload.dart';
import '../services/api_service.dart';

/// Riwayat dan rincian pesanan, seluruhnya dari server.
class OrderProvider extends ChangeNotifier {
  List<OrderModel> _orders = const [];
  final Map<int, OrderModel> _details = <int, OrderModel>{};

  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isFromCache = false;
  String? _errorMessage;
  int _loadSeq = 0;
  int? _userId;
  DateTime? _lastLoaded;
  DateTime? _lastUpdatedAt;

  final Set<int> _loadingDetailIds = <int>{};
  final Set<int> _busyOrderIds = <int>{};
  final Map<int, String> _detailErrors = <int, String>{};
  final Map<int, List<OrderDocumentation>> _documentations =
      <int, List<OrderDocumentation>>{};
  final Set<int> _loadingDocumentationIds = <int>{};
  final Set<int> _uploadingDocumentationIds = <int>{};
  final Map<int, String> _documentationErrors = <int, String>{};

  List<OrderModel> get orders => _orders;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  bool get isFromCache => _isFromCache;
  DateTime? get lastUpdatedAt => _lastUpdatedAt;
  String? get errorMessage => _errorMessage;
  bool get isEmpty => _orders.isEmpty;

  OrderModel? detail(int id) => _details[id];
  String? detailError(int id) => _detailErrors[id];
  bool isLoadingDetail(int id) => _loadingDetailIds.contains(id);
  bool isBusy(int id) => _busyOrderIds.contains(id);
  List<OrderDocumentation> documentations(int orderId) =>
      _documentations[orderId] ?? const <OrderDocumentation>[];
  bool isLoadingDocumentations(int orderId) =>
      _loadingDocumentationIds.contains(orderId);
  bool isUploadingDocumentations(int orderId) =>
      _uploadingDocumentationIds.contains(orderId);
  String? documentationError(int orderId) => _documentationErrors[orderId];

  void bindUser(int? userId) {
    if (userId == _userId) return;
    _userId = userId;
    _loadSeq++;
    _orders = const [];
    _details.clear();
    _isLoading = false;
    _hasLoaded = false;
    _isFromCache = false;
    _errorMessage = null;
    _lastLoaded = null;
    _lastUpdatedAt = null;
    _loadingDetailIds.clear();
    _busyOrderIds.clear();
    _detailErrors.clear();
    _documentations.clear();
    _loadingDocumentationIds.clear();
    _uploadingDocumentationIds.clear();
    _documentationErrors.clear();
    unawaited(HiveCacheService.instance.clearOrders());
  }

  Future<void> loadIfStale({Duration maxAge = const Duration(seconds: 20)}) {
    if (_isLoading) return Future<void>.value();
    final last = _lastLoaded;
    if (last != null && DateTime.now().difference(last) < maxAge) {
      return Future<void>.value();
    }
    return loadOrders();
  }

  Future<void> loadOrders() async {
    final seq = ++_loadSeq;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final result = await ApiService.getOrders();
      if (seq != _loadSeq) return;
      _orders = _sortNewestFirst(result);
      _hasLoaded = true;
      _isFromCache = false;
      _lastLoaded = DateTime.now();
      _lastUpdatedAt = _lastLoaded;
      await _persistCache();
    } on ApiException catch (e) {
      if (seq != _loadSeq) return;
      if (!_tryLoadFromCache()) {
        _errorMessage = e.message;
      }
    } catch (_) {
      if (seq != _loadSeq) return;
      if (!_tryLoadFromCache()) {
        _errorMessage = 'Pesanan belum dapat dimuat. Silakan coba lagi.';
      }
    } finally {
      if (seq == _loadSeq) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  bool _tryLoadFromCache() {
    final cached = HiveCacheService.instance.getOrders();
    if (cached == null || cached.isEmpty) return false;
    _orders = _sortNewestFirst(
      cached.map((e) => OrderModel.fromJson(e)).toList(),
    );
    _hasLoaded = true;
    _isFromCache = true;
    _lastUpdatedAt = HiveCacheService.instance.getOrdersCachedAt();
    _errorMessage = null;
    return true;
  }

  /// Memuat rincian pesanan. Mengembalikan pesan galat bila gagal.
  Future<String?> loadDetail(int id) async {
    if (_loadingDetailIds.contains(id)) return null;
    _loadingDetailIds.add(id);
    _detailErrors.remove(id);
    notifyListeners();
    String? error;
    try {
      _store(await ApiService.getOrder(id));
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Rincian pesanan belum dapat dimuat. Silakan coba lagi.';
    } finally {
      _loadingDetailIds.remove(id);
      if (error != null) _detailErrors[id] = error;
      notifyListeners();
    }
    return error;
  }

  /// Memuat daftar foto dokumentasi milik pesanan.
  Future<String?> loadDocumentations(int orderId) async {
    if (_loadingDocumentationIds.contains(orderId)) return null;
    _loadingDocumentationIds.add(orderId);
    _documentationErrors.remove(orderId);
    notifyListeners();
    String? error;
    try {
      final docs = await ApiService.getOrderDocumentations(orderId);
      docs.sort((a, b) => a.id.compareTo(b.id));
      _documentations[orderId] = docs;
    } on ApiException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Dokumentasi pesanan belum dapat dimuat. Silakan coba lagi.';
    } finally {
      _loadingDocumentationIds.remove(orderId);
      if (error != null) _documentationErrors[orderId] = error;
      notifyListeners();
    }
    return error;
  }

  /// Mengunggah satu atau beberapa foto dokumentasi sekaligus.
  Future<String?> uploadDocumentations(
    int orderId,
    List<PhotoUpload> photos,
  ) async {
    if (_uploadingDocumentationIds.contains(orderId)) {
      return 'Unggahan dokumentasi masih berlangsung.';
    }
    if (photos.isEmpty) return 'Pilih minimal satu foto dokumentasi.';
    _uploadingDocumentationIds.add(orderId);
    notifyListeners();
    try {
      final uploaded = await ApiService.uploadOrderDocumentations(
        orderId,
        photos,
      );
      final merged = List<OrderDocumentation>.of(documentations(orderId));
      for (final doc in uploaded) {
        if (!merged.any((existing) => existing.id == doc.id)) {
          merged.add(doc);
        }
      }
      merged.sort((a, b) => a.id.compareTo(b.id));
      _documentations[orderId] = merged;
      _documentationErrors.remove(orderId);
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Dokumentasi pesanan belum dapat diunggah. Silakan coba lagi.';
    } finally {
      _uploadingDocumentationIds.remove(orderId);
      notifyListeners();
    }
  }

  /// Menyimpan pesanan baru (misalnya hasil checkout) tanpa request tambahan.
  void upsert(OrderModel order) {
    _store(order);
    notifyListeners();
  }

  /// Pelanggan menandai pesanan selesai. Mengembalikan null bila berhasil.
  Future<String?> completeOrder(int id) => _mutate(
    id,
    () => ApiService.completeOrder(id),
    'Pesanan belum dapat diselesaikan. Silakan coba lagi.',
  );

  Future<String?> confirmPayment(int id, int paymentMethodId) => _mutate(
    id,
    () => ApiService.confirmPayment(id, paymentMethodId),
    'Pembayaran belum dapat dikonfirmasi. Silakan coba lagi.',
  );

  Future<String?> requestCancellation(
    int id,
    String reasonCode,
    String? reasonOther,
  ) => _mutate(
    id,
    () => ApiService.requestCancellation(id, reasonCode, reasonOther),
    'Permintaan pembatalan gagal dikirim. Silakan coba lagi.',
  );

  Future<String?> confirmCancellation(int id) => _mutate(
    id,
    () => ApiService.confirmCancellation(id),
    'Konfirmasi pembatalan gagal diproses. Silakan coba lagi.',
  );

  Future<String?> rejectCancellation(int id, String reason) => _mutate(
    id,
    () => ApiService.rejectCancellation(id, reason),
    'Penolakan pembatalan gagal diproses. Silakan coba lagi.',
  );

  Future<String?> deleteOrder(int id) async {
    if (_busyOrderIds.contains(id)) return null;
    _busyOrderIds.add(id);
    notifyListeners();
    try {
      await ApiService.deleteOrder(id);
      _orders = _orders.where((o) => o.id != id).toList();
      _details.remove(id);
      unawaited(_persistCache());
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return 'Pesanan belum dapat dihapus dari riwayat.';
    } finally {
      _busyOrderIds.remove(id);
      notifyListeners();
    }
  }

  Future<String?> _mutate(
    int id,
    Future<OrderModel> Function() action,
    String fallbackMessage,
  ) async {
    if (_busyOrderIds.contains(id)) return null;
    _busyOrderIds.add(id);
    notifyListeners();
    try {
      _store(await action());
      return null;
    } on ApiException catch (e) {
      return e.message;
    } catch (_) {
      return fallbackMessage;
    } finally {
      _busyOrderIds.remove(id);
      notifyListeners();
    }
  }

  void _store(OrderModel order) {
    final previous = _details[order.id];
    // Respons ringkas (mis. dari aksi status) bisa tanpa item; jangan hilangkan item lama.
    final merged = order.items.isEmpty && previous != null
        ? _withItems(order, previous)
        : order;
    _details[order.id] = merged;

    final index = _orders.indexWhere((o) => o.id == order.id);
    final next = List<OrderModel>.of(_orders);
    if (index == -1) {
      next.insert(0, merged);
    } else {
      next[index] = merged;
    }
    _orders = _sortNewestFirst(next);
    _lastUpdatedAt = DateTime.now();
    unawaited(_persistCache());
  }

  Future<void> _persistCache() async {
    await HiveCacheService.instance.setOrders(
      _orders.map((e) => e.toJson()).toList(),
    );
  }

  OrderModel _withItems(OrderModel order, OrderModel source) => OrderModel(
    id: order.id,
    namaPenerima: order.namaPenerima,
    alamatPenerima: order.alamatPenerima,
    latitude: order.latitude,
    longitude: order.longitude,
    accuracy: order.accuracy,
    kurirId: order.kurirId,
    courier: order.courier ?? source.courier,
    paymentMethodId: order.paymentMethodId,
    paymentMethod: order.paymentMethod ?? source.paymentMethod,
    subtotal: order.subtotal,
    ongkir: order.ongkir,
    totalHarga: order.totalHarga,
    status: order.status,
    tanggalAntar: order.tanggalAntar,
    createdAt: order.createdAt ?? source.createdAt,
    idempotencyKey: order.idempotencyKey,
    items: source.items,
  );

  List<OrderModel> _sortNewestFirst(List<OrderModel> list) {
    final sorted = List<OrderModel>.of(list);
    sorted.sort((a, b) {
      final da = DateTime.tryParse(a.createdAt ?? '');
      final db = DateTime.tryParse(b.createdAt ?? '');
      if (da != null && db != null) {
        final byDate = db.compareTo(da);
        if (byDate != 0) return byDate;
      }
      return b.id.compareTo(a.id);
    });
    return sorted;
  }
}

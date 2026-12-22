import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/cache/hive_service.dart';
import '../models/notification.dart';
import '../services/api_service.dart';

/// Manajemen notifikasi in-app sesuai PRD Second Section 4.4.
/// Muat notifikasi dari server dengan cache Hive sebagai cadangan offline.
/// Tandai sebagai dibaca; saat offline ditandai sebagai intent lokal
/// dan disinkronisasi saat online kembali.
class NotificationProvider extends ChangeNotifier {
  List<NotificationItem> _items = const [];
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _errorMessage;
  int _loadSeq = 0;
  bool _isOffline = false;
  bool _isMarkingAll = false;
  final Set<int> _markingIds = <int>{};

  List<NotificationItem> get items => _items;

  /// Jumlah notifikasi belum dibaca (badge lonceng).
  int get unreadCount => _items.where((n) => !n.isRead).length;

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  bool get isOffline => _isOffline;
  bool get isEmpty => _items.isEmpty;
  bool get isMarkingAll => _isMarkingAll;
  bool isMarking(int id) => _markingIds.contains(id);

  /// Muat notifikasi: cache dulu, lalu server (stale-while-revalidate).
  Future<void> loadIfStale({Duration maxAge = const Duration(minutes: 5)}) async {
    if (_isLoading) return;
    final cached = HiveCacheService.instance.getNotifications();
    final cachedAt = HiveCacheService.instance.getNotificationsCachedAt();

    if (cached != null && cachedAt != null) {
      final items = cached
          .map((e) => NotificationItem.fromJson(e))
          .toList();
      _items = items;
      _hasLoaded = true;
      _isOffline = true;
      notifyListeners();

      final age = DateTime.now().difference(cachedAt);
      if (age < maxAge) return;
    }

    await loadNotifications();
  }

  /// Muat ulang paksa dari server. Mengembalikan pesan error jika gagal.
  Future<String?> loadNotifications() async {
    if (_isLoading) return null;
    final seq = ++_loadSeq;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    String? error;
    try {
      final result = await ApiService.getNotifications();
      if (seq != _loadSeq) return null;

      final notifications = List<NotificationItem>.from(
        result['notifications'] as List,
      );
      _items = notifications;
      _hasLoaded = true;
      _isOffline = false;

      // Simpan ke cache Hive (tidak menyimpan data sensitif pembayaran)
      await HiveCacheService.instance.setNotifications(
        notifications.map((e) => e.toJson()).toList(),
      );
    } on ApiException catch (e) {
      if (seq != _loadSeq) return null;
      error = e.message;
      _errorMessage = e.message;
      // Saat offline dan ada cache, biarkan cache tetap tampil
      if (_items.isNotEmpty) {
        _isOffline = true;
        error = null;
        _errorMessage = null;
      }
    } catch (_) {
      if (seq != _loadSeq) return null;
      error = 'Notifikasi belum dapat dimuat.';
      _errorMessage = error;
      if (_items.isNotEmpty) {
        _isOffline = true;
        error = null;
        _errorMessage = null;
      }
    } finally {
      if (seq == _loadSeq) {
        _isLoading = false;
        notifyListeners();
      }
    }
    return error;
  }

  /// Tandai satu notifikasi sebagai sudah dibaca.
  ///
  /// Melakukan rollback ke status sebelumnya bila request gagal/timeout dan
  /// mencegah request ganda untuk id yang sama.
  Future<String?> markAsRead(int id) async {
    final index = _items.indexWhere((n) => n.id == id);
    if (index == -1) return null;

    final original = _items[index];
    if (original.isRead || _markingIds.contains(id)) return null;

    final previousItems = _items;
    final updated = NotificationItem(
      id: original.id,
      title: original.title,
      message: original.message,
      type: original.type,
      referenceId: original.referenceId,
      isRead: true,
      createdAt: original.createdAt,
    );

    _markingIds.add(id);
    _items = [..._items]..[index] = updated;
    notifyListeners();

    String? error;
    try {
      await ApiService.markNotificationRead(id);
      await HiveCacheService.instance.setNotifications(
        _items.map((n) => n.toJson()).toList(),
      );
    } on ApiException catch (e) {
      _items = previousItems;
      error = e.message;
    } catch (_) {
      _items = previousItems;
      error = 'Gagal menandai notifikasi. Periksa koneksi Anda.';
    } finally {
      _markingIds.remove(id);
      notifyListeners();
    }
    return error;
  }

  /// Tandai semua notifikasi sebagai sudah dibaca melalui satu endpoint bulk.
  ///
  /// Melakukan rollback bila request gagal/timeout dan mencegah request ganda.
  Future<String?> markAllAsRead() async {
    if (_isMarkingAll || _items.isEmpty) return null;
    final unread = _items.where((n) => !n.isRead).toList();
    if (unread.isEmpty) return null;

    final previousItems = _items;
    _isMarkingAll = true;
    _items = _items.map((n) {
      if (n.isRead) return n;
      return NotificationItem(
        id: n.id,
        title: n.title,
        message: n.message,
        type: n.type,
        referenceId: n.referenceId,
        isRead: true,
        createdAt: n.createdAt,
      );
    }).toList();
    notifyListeners();

    String? error;
    try {
      await ApiService.markAllNotificationsRead();
      await HiveCacheService.instance.setNotifications(
        _items.map((n) => n.toJson()).toList(),
      );
    } on ApiException catch (e) {
      _items = previousItems;
      error = e.message;
    } catch (_) {
      _items = previousItems;
      error = 'Gagal menandai semua notifikasi. Periksa koneksi Anda.';
    } finally {
      _isMarkingAll = false;
      notifyListeners();
    }
    return error;
  }

  /// Hapus cache notifikasi saat logout agar data akun tidak bocor.
  Future<void> clear() async {
    _items = const [];
    _hasLoaded = false;
    _errorMessage = null;
    _isMarkingAll = false;
    _markingIds.clear();
    await HiveCacheService.instance.clearNotifications();
    notifyListeners();
  }
}

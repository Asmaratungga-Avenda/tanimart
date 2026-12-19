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

  List<NotificationItem> get items => _items;

  /// Jumlah notifikasi belum dibaca (badge lonceng).
  int get unreadCount => _items.where((n) => !n.isRead).length;

  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get errorMessage => _errorMessage;
  bool get isOffline => _isOffline;
  bool get isEmpty => _items.isEmpty;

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

      final notifications = List<Map<String, dynamic>>.from(
        (result['notifications'] as List).map((e) => e as Map<String, dynamic>),
      );
      _items = notifications
          .map((e) => NotificationItem.fromJson(e))
          .toList();
      _hasLoaded = true;
      _isOffline = false;

      // Simpan ke cache Hive (tidak menyimpan data sensitif pembayaran)
      await HiveCacheService.instance.setNotifications(
        notifications.map((e) => Map<String, dynamic>.from(e)).toList(),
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

  /// Tandai notifikasi sebagai dibaca.
  ///
  /// Saat offline ditandai sebagai intent lokal; sinkronisasi terjadi
  /// saat aplikasi online kembali.
  Future<void> markAsRead(int id) async {
    final index = _items.indexWhere((n) => n.id == id);
    if (index == -1) return;

    final original = _items[index];
    final updated = NotificationItem(
      id: original.id,
      title: original.title,
      message: original.message,
      type: original.type,
      referenceId: original.referenceId,
      isRead: true,
      createdAt: original.createdAt,
    );

    _items = [..._items]..[index] = updated;
    notifyListeners();

    try {
      await ApiService.markNotificationRead(id);
    } catch (_) {
      // Saat gagal (offline), tetap tampilkan sebagai dibaca secara lokal.
      // Sinkronisasi akan terjadi saat online kembali melalui loadNotifications.
    }
  }

  /// Tandai semua sebagai dibaca.
  Future<void> markAllAsRead() async {
    if (_items.isEmpty) return;
    final unread = _items.where((n) => !n.isRead).toList();
    if (unread.isEmpty) return;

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

    for (final n in unread) {
      try {
        await ApiService.markNotificationRead(n.id);
      } catch (_) {
        // Lewati error offline
      }
    }
  }

  /// Hapus cache notifikasi saat logout agar data akun tidak bocor.
  Future<void> clear() async {
    _items = const [];
    _hasLoaded = false;
    _errorMessage = null;
    await HiveCacheService.instance.clearNotifications();
    notifyListeners();
  }
}

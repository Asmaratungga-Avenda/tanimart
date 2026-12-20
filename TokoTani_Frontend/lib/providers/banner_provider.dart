import 'package:flutter/foundation.dart';

import '../services/api_service.dart';

/// State banner promo untuk carousel beranda.
class BannerProvider extends ChangeNotifier {
  List<Map<String, dynamic>> _banners = const [];
  bool _isLoading = true;
  bool _disposed = false;
  String? _errorMessage;
  int _currentPage = 0;

  List<Map<String, dynamic>> get banners => _banners;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int get currentPage => _currentPage;

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    _notify();

    try {
      final banners = await ApiService.getBanners();
      if (_disposed) return;
      final validBanners = banners
          .where((banner) {
            final image = banner['url'] ?? banner['gambar'];
            return image is String && image.trim().isNotEmpty;
          })
          .toList(growable: false);
      _banners = validBanners;
      _currentPage = 0;
      if (banners.isNotEmpty && validBanners.isEmpty) {
        _errorMessage = 'Banner tidak memiliki alamat gambar yang valid.';
      } else if (banners.isEmpty) {
        _errorMessage = 'Belum ada banner yang tersedia.';
      }
    } on ApiException catch (error) {
      if (_disposed) return;
      _banners = const [];
      _errorMessage = error.message;
    } catch (error) {
      if (_disposed) return;
      _banners = const [];
      _errorMessage = 'Banner belum dapat dimuat. Silakan coba lagi.';
      debugPrint('Unable to load banners: $error');
    } finally {
      if (!_disposed) {
        _isLoading = false;
        _notify();
      }
    }
  }

  void setCurrentPage(int page) {
    if (_currentPage == page) return;
    _currentPage = page;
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

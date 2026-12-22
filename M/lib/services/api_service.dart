import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/config/api_config.dart';
import '../models/administrative_address.dart';
import '../models/cart_item.dart';
import '../models/category.dart' as category_model;
import '../models/courier.dart';
import '../models/destination_resolution.dart';
import '../models/delivery_tracking.dart';
import '../models/notification.dart';
import '../models/order.dart';
import '../models/order_documentation.dart';
import '../models/payment_method.dart';
import '../models/payment_transaction.dart';
import '../models/photo_upload.dart';
import '../models/product.dart';
import '../models/product_rating.dart';
import '../models/shipping_destination.dart';
import '../models/shipping_quote.dart';

/// Empat keadaan layar wajib sesuai ketentuan Rubrik Kriteria 7.
enum KeadaanMuat { memuat, berhasil, kosong, galat }

/// Klasifikasi jenis galat API wajib sesuai ketentuan Rubrik Kriteria 6.
enum ApiErrorType {
  connection,
  timeout,
  validation,
  conflict,
  server,
  notFound,
  other,
}

/// Kelas representasi galat API terstruktur.
class ApiException implements Exception {
  final int statusCode;
  final String message;
  final ApiErrorType errorType;
  final Map<String, dynamic> errors;

  const ApiException({
    required this.statusCode,
    required this.message,
    required this.errorType,
    this.errors = const {},
  });

  Map<String, String> get fieldErrors {
    final result = <String, String>{};
    errors.forEach((key, val) {
      if (val is List && val.isNotEmpty) {
        result[key] = val.first.toString();
      } else if (val != null) {
        result[key] = val.toString();
      }
    });
    return result;
  }

  @override
  String toString() => message;
}

/// Respons keranjang belanja dari server.
class CartResponse {
  final List<CartItem> items;
  final int subtotal;

  const CartResponse({required this.items, required this.subtotal});
}

/// Respons produk berhalaman (pagination).
class ProductPage {
  final List<Product> products;
  final int currentPage;
  final int lastPage;
  final int total;
  final bool hasMore;

  const ProductPage({
    required this.products,
    required this.currentPage,
    required this.lastPage,
    required this.total,
    required this.hasMore,
  });
}

class ApiService {
  static void Function()? onUnauthorized;

  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _tokenKey = 'sanctum_token';
  static bool _unauthorizedNotified = false;
  @visibleForTesting
  static http.Client httpClient = http.Client();
  @visibleForTesting
  static Future<String?> Function()? authTokenReader;

  static void resetUnauthorizedGuard() {
    _unauthorizedNotified = false;
  }

  static Future<String?> readAuthToken() =>
      authTokenReader?.call() ?? _secureStorage.read(key: _tokenKey);

  static Future<void> clearAuthToken() => _secureStorage.delete(key: _tokenKey);

  /// Memanggil callback sesi kedaluwarsa hanya sekali sampai login berikutnya,
  /// sehingga beberapa request paralel yang sama-sama menerima 401 tidak
  /// memicu pembersihan sesi berulang.
  static void _notifyUnauthorized() {
    if (_unauthorizedNotified) return;
    final callback = onUnauthorized;
    if (callback == null) return;
    _unauthorizedNotified = true;
    callback();
  }

  static Future<Map<String, String>> _headers({
    Map<String, String>? extraHeaders,
    bool multipart = false,
  }) async {
    final token = await readAuthToken();
    final headers = <String, String>{};
    if (!multipart) {
      headers['Content-Type'] = 'application/json';
    }
    headers.addAll({'Accept': 'application/json', ...?extraHeaders});
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  static Uri _uri(String path, [Map<String, String>? query]) {
    return Uri.parse(
      '${ApiConfig.baseUrl}$path',
    ).replace(queryParameters: query);
  }

  static Map<String, dynamic> _decodeResponse(
    http.Response response, {
    bool notifyUnauthorized = true,
  }) {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw ApiException(
        statusCode: response.statusCode,
        message: response.statusCode >= 500
            ? 'Terjadi gangguan pada server internal (500).'
            : 'Format balasan server tidak dapat dibaca.',
        errorType: response.statusCode >= 500
            ? ApiErrorType.server
            : ApiErrorType.other,
      );
    }

    final body = decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{};
    final isSuccessStatus = body['status'] == 'sukses';
    final isHttpSuccess =
        response.statusCode >= 200 && response.statusCode < 300;

    if (response.statusCode == 401 && notifyUnauthorized) {
      _notifyUnauthorized();
    }

    if (!isHttpSuccess || !isSuccessStatus) {
      final code = int.tryParse('${body['code']}') ?? response.statusCode;
      final rawErrors = body['errors'];
      final errorsMap = rawErrors is Map
          ? Map<String, dynamic>.from(rawErrors)
          : const <String, dynamic>{};

      ApiErrorType type;
      String defaultMsg;

      switch (code) {
        case 404:
          type = ApiErrorType.notFound;
          defaultMsg = 'Data yang diminta tidak ditemukan.';
          break;
        case 409:
          type = ApiErrorType.conflict;
          defaultMsg =
              'Stok tidak mencukupi atau permintaan bertentangan dengan server.';
          break;
        case 422:
          type = ApiErrorType.validation;
          defaultMsg =
              'Validasi gagal. Periksa kembali kolom formulir yang bertanda merah.';
          break;
        case 500:
          type = ApiErrorType.server;
          defaultMsg =
              'Terjadi kesalahan pada server. Silakan coba beberapa saat lagi.';
          break;
        default:
          type = ApiErrorType.other;
          defaultMsg = 'Permintaan gagal diproses oleh server.';
      }

      final serverMessage = body['message']?.toString();
      throw ApiException(
        statusCode: code,
        message: (serverMessage != null && serverMessage.trim().isNotEmpty)
            ? serverMessage
            : defaultMsg,
        errorType: type,
        errors: errorsMap,
      );
    }

    return body;
  }

  static dynamic _extractData(Map<String, dynamic> body) =>
      body['data'] ?? body;

  static Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    final response = await _send('POST', '/auth/login', {
      'email': email.trim(),
      'password': password,
    });
    return _storeAuthResponse(response);
  }

  static Future<Map<String, dynamic>> loginWithGoogle(String idToken) async {
    final response = await _send('POST', '/auth/google', {
      'id_token': idToken.trim(),
    });
    return _storeAuthResponse(response);
  }

  static Future<Map<String, dynamic>> register(
    String name,
    String email,
    String password,
  ) async {
    final response = await _send('POST', '/auth/register', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'password_confirmation': password,
    });
    return _storeAuthResponse(response);
  }

  static Future<Map<String, dynamic>> currentUser() async {
    try {
      final response = await httpClient
          .get(_uri('/auth/me'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _requireMap(_extractData(body), 'profil pelanggan');
      return _requireMap(data['user'] ?? data, 'profil pelanggan');
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<void> logout() async {
    try {
      await _send('POST', '/auth/logout');
    } finally {
      await clearAuthToken();
    }
  }

  /// POST /api/profile/avatar (multipart, field `avatar`).
  static Future<Map<String, dynamic>> updateAvatar(PhotoUpload photo) async {
    try {
      final body = await _sendMultipart(
        '/profile/avatar',
        files: [MapEntry('avatar', photo)],
      );
      return _extractUser(body);
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// DELETE /api/profile/avatar.
  static Future<Map<String, dynamic>> deleteAvatar() async {
    try {
      final body = await _send('DELETE', '/profile/avatar');
      return _extractUser(body);
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Map<String, dynamic> _extractUser(Map<String, dynamic> body) {
    final data = _requireMap(_extractData(body), 'profil pelanggan');
    final user = data['user'];
    if (user is Map) return Map<String, dynamic>.from(user);
    if (data['id'] != null) return data;
    throw _invalidResponse('profil pelanggan');
  }

  // =========================================================================
  // DOKUMENTASI PESANAN (file privat, wajib autentikasi)
  // =========================================================================

  /// GET /api/pesanan/{id}/dokumentasi
  static Future<List<OrderDocumentation>> getOrderDocumentations(
    int orderId,
  ) async {
    try {
      final response = await httpClient
          .get(_uri('/pesanan/$orderId/dokumentasi'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final list = _requireList(_extractData(body), 'dokumentasi pesanan');
      return list
          .map(
            (item) => OrderDocumentation.fromJson(
              _requireMap(item, 'dokumentasi pesanan'),
            ),
          )
          .toList();
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// POST /api/pesanan/{id}/dokumentasi (multipart, field `photos[]`).
  static Future<List<OrderDocumentation>> uploadOrderDocumentations(
    int orderId,
    List<PhotoUpload> photos, {
    String? description,
  }) async {
    if (photos.isEmpty) {
      throw const ApiException(
        statusCode: 422,
        message: 'Pilih minimal satu foto dokumentasi.',
        errorType: ApiErrorType.validation,
      );
    }
    try {
      final body = await _sendMultipart(
        '/pesanan/$orderId/dokumentasi',
        fields: {
          if (description != null && description.trim().isNotEmpty)
            'description': description.trim(),
        },
        files: [for (final photo in photos) MapEntry('photos[]', photo)],
      );
      final data = _requireMap(_extractData(body), 'dokumentasi pesanan');
      final rawList = data['documentations'];
      final rawSingle = data['documentation'];
      final docs = <OrderDocumentation>[];
      if (rawList is List) {
        for (final item in rawList) {
          docs.add(
            OrderDocumentation.fromJson(
              _requireMap(item, 'dokumentasi pesanan'),
            ),
          );
        }
      } else if (rawSingle is Map) {
        docs.add(
          OrderDocumentation.fromJson(Map<String, dynamic>.from(rawSingle)),
        );
      }
      if (docs.isEmpty) throw _invalidResponse('dokumentasi pesanan');
      return docs;
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// GET /api/pesanan/{id}/dokumentasi/{dokumentasi}/file
  ///
  /// Mengembalikan byte gambar dari disk privat. Jangan memakai URL publik.
  static Future<Uint8List> getOrderDocumentationFile(
    int orderId,
    int documentationId,
  ) async {
    try {
      final response = await httpClient
          .get(
            _uri('/pesanan/$orderId/dokumentasi/$documentationId/file'),
            headers: await _headers(),
          )
          .timeout(ApiConfig.timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _decodeResponse(response);
      }
      final contentType =
          response.headers['content-type']?.toLowerCase().trim() ?? '';
      if (contentType.isNotEmpty && !contentType.startsWith('image/')) {
        throw _invalidResponse('file dokumentasi');
      }
      if (response.bodyBytes.isEmpty) {
        throw _invalidResponse('file dokumentasi');
      }
      return response.bodyBytes;
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<Map<String, dynamic>> _storeAuthResponse(
    Map<String, dynamic> response,
  ) async {
    final data = _requireMap(_extractData(response), 'autentikasi');
    final token = data['token'];
    if (token is! String || token.isEmpty) {
      throw _invalidResponse('autentikasi');
    }
    await _secureStorage.write(key: _tokenKey, value: token);
    _unauthorizedNotified = false;
    return _requireMap(data['user'], 'profil pelanggan');
  }

  static ApiException _invalidResponse(String resource) => ApiException(
    statusCode: 502,
    message: 'Format respons $resource dari server tidak valid.',
    errorType: ApiErrorType.other,
  );

  static List<dynamic> _requireList(dynamic data, String resource) {
    if (data is! List) throw _invalidResponse(resource);
    return data;
  }

  static Map<String, dynamic> _requireMap(dynamic data, String resource) {
    if (data is! Map) throw _invalidResponse(resource);
    return Map<String, dynamic>.from(data);
  }

  static ApiException _handleNetworkError(Object error) {
    if (error is ApiException) return error;

    if (error is TimeoutException) {
      return const ApiException(
        statusCode: 408,
        message: 'Server tidak membalas tepat waktu. Silakan coba lagi.',
        errorType: ApiErrorType.timeout,
      );
    }

    if (error is SocketException || error is http.ClientException) {
      return const ApiException(
        statusCode: 0,
        message:
            'Sambungan ke server gagal. Pastikan server Laravel aktif dan periksa jaringan Anda.',
        errorType: ApiErrorType.connection,
      );
    }

    return const ApiException(
      statusCode: 500,
      message: 'Terjadi gangguan pada sistem. Silakan coba beberapa saat lagi.',
      errorType: ApiErrorType.other,
    );
  }

  // =========================================================================
  // KERANJANG BELANJA
  // =========================================================================

  static Future<CartResponse> getCart() async {
    try {
      final response = await httpClient
          .get(_uri('/keranjang'), headers: await _headers())
          .timeout(ApiConfig.timeout);

      final body = _decodeResponse(response);
      final data = _extractData(body);

      dynamic rawItems;
      dynamic rawSubtotal;
      if (data is Map) {
        final map = Map<String, dynamic>.from(data);
        rawItems = map['items'] ?? map['detail'] ?? map['keranjang'];
        rawSubtotal = map['subtotal'];
      } else if (data is List) {
        rawItems = data;
        rawSubtotal = body['subtotal'];
      } else {
        throw _invalidResponse('keranjang');
      }

      if (rawItems is! List) throw _invalidResponse('keranjang');
      final subtotal = int.tryParse('$rawSubtotal');
      if (subtotal == null || subtotal < 0) throw _invalidResponse('keranjang');
      final items = rawItems
          .map((item) => CartItem.fromJson(_requireMap(item, 'item keranjang')))
          .toList();
      return CartResponse(items: items, subtotal: subtotal);
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<void> addCart(int produkId, int jumlah) async {
    await _send('POST', '/keranjang', {
      'produk_id': produkId,
      'jumlah': jumlah,
    });
  }

  static Future<void> updateCart(int cartId, int jumlah) async {
    await _send('PUT', '/keranjang/$cartId', {'jumlah': jumlah});
  }

  static Future<void> deleteCart(int cartId) async {
    await _send('DELETE', '/keranjang/$cartId');
  }

  static Future<void> clearCart() async {
    await _send('DELETE', '/keranjang');
  }

  // =========================================================================
  // PRODUK (pagination + upload)
  // =========================================================================

  /// Ambil produk berhalaman.
  ///
  /// [page] halaman (awal 1), [perPage] jumlah per halaman,
  /// [kategori] filter kategori, [cari] kata kunci pencarian.
  static Future<ProductPage> getProductsPage({
    int page = 1,
    int perPage = 15,
    String? kategori,
    String? cari,
  }) async {
    try {
      final query = <String, String>{
        'page': page.toString(),
        'per_page': perPage.toString(),
        if (kategori != null && kategori.isNotEmpty) 'kategori': kategori,
        if (cari != null && cari.isNotEmpty) 'cari': cari,
      };
      final response = await httpClient
          .get(_uri('/produk', query), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      final meta = body['meta'] is Map
          ? Map<String, dynamic>.from(body['meta'])
          : <String, dynamic>{};

      List<dynamic> rawList;
      int currentPage = 1;
      int lastPage = 1;
      int total = 0;

      if (data is Map) {
        rawList = _requireList(data['data'], 'produk');
        currentPage = int.tryParse('${data['current_page'] ?? 1}') ?? 1;
        lastPage = int.tryParse('${data['last_page'] ?? 1}') ?? 1;
        total = int.tryParse('${data['total'] ?? 0}') ?? 0;
      } else if (data is List) {
        rawList = data;
        // Ambil pagination dari meta bila tersedia
        currentPage = int.tryParse('${meta['current_page'] ?? 1}') ?? 1;
        lastPage = int.tryParse('${meta['last_page'] ?? 1}') ?? 1;
        total =
            int.tryParse('${meta['total'] ?? rawList.length}') ??
            rawList.length;
      } else {
        throw _invalidResponse('produk');
      }

      final products = rawList
          .map((e) => Product.fromJson(_requireMap(e, 'produk')))
          .toList();

      return ProductPage(
        products: products,
        currentPage: currentPage,
        lastPage: lastPage.clamp(1, 100),
        total: total,
        hasMore: currentPage < lastPage,
      );
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Ambil semua produk (kompatibilitas lama, muat semua halaman).
  static Future<List<Product>> getProducts() async {
    final products = <Product>[];
    var page = 1;
    var lastPage = 1;
    do {
      final pageResult = await getProductsPage(page: page, perPage: 50);
      products.addAll(pageResult.products);
      lastPage = pageResult.lastPage;
      page++;
    } while (page <= lastPage && page <= 20);
    return products;
  }

  /// Detail produk berdasarkan ID.
  static Future<Product> getProduct(int id) async {
    try {
      final response = await httpClient
          .get(_uri('/produk/$id'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      return Product.fromJson(_requireMap(data, 'produk'));
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Ringkasan rating, ulasan pelanggan, dan rating milik pengguna saat ini.
  static Future<ProductRatingSummary> getProductRatings(int productId) async {
    try {
      final response = await httpClient
          .get(_uri('/produk/$productId/rating'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _requireMap(_extractData(body), 'rating produk');
      return ProductRatingSummary.fromJson(data);
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Mengirim atau memperbarui rating pelanggan untuk satu produk.
  static Future<ProductRatingSummary> submitProductRating(
    int productId,
    int rating, {
    String? ulasan,
  }) async {
    try {
      final trimmed = ulasan?.trim() ?? '';
      final response = await _send('POST', '/produk/$productId/rating', {
        'rating': rating,
        if (trimmed.isNotEmpty) 'ulasan': trimmed,
      });
      final data = _requireMap(_extractData(response), 'rating produk');
      return ProductRatingSummary.fromJson(data);
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Daftar kategori.
  static Future<List<category_model.ProductCategory>> getCategories() async {
    try {
      final response = await httpClient
          .get(_uri('/kategori'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      final list = _requireList(data, 'kategori');
      final names = <category_model.ProductCategory>[];
      for (final item in list) {
        final category = category_model.ProductCategory.fromJson(
          _requireMap(item, 'kategori'),
        );
        if (category.nama.trim().isNotEmpty &&
            !names.any(
              (c) => c.nama.toLowerCase() == category.nama.toLowerCase(),
            )) {
          names.add(category);
        }
      }
      return names;
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Daftar banner.
  static Future<List<Map<String, dynamic>>> getBanners() async {
    try {
      final response = await httpClient
          .get(_uri('/banners'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      final list = _requireList(data, 'banner');
      return list.cast<Map<String, dynamic>>();
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  // =========================================================================
  // PRODUK CRUD (admin) + upload gambar multipart
  // =========================================================================

  /// Upload satu file gambar produk ke endpoint admin /api/produk (multipart).
  /// Field gambar sesuai backend: `gambar`.
  static Future<Map<String, dynamic>> uploadProduct({
    required File image,
    required String nama,
    required int harga,
    required int stok,
    required String kategori,
    required String satuanJual,
    required bool tersedia,
    required bool mudahRusak,
    String? deskripsi,
  }) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConfig.baseUrl}/produk'),
    );

    final token = await readAuthToken();
    if (token != null && token.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $token';
    }
    request.headers['Accept'] = 'application/json';

    final stream = http.ByteStream(image.openRead());
    final length = await image.length();
    request.files.add(
      http.MultipartFile(
        'gambar',
        stream,
        length,
        filename: image.path.split('/').last,
      ),
    );

    request.fields['nama'] = nama;
    request.fields['harga'] = harga.toString();
    request.fields['kategori'] = kategori;
    request.fields['stok'] = stok.toString();
    request.fields['tersedia'] = tersedia ? '1' : '0';
    request.fields['deskripsi'] = deskripsi ?? '';
    request.fields['satuan_jual'] = satuanJual;
    request.fields['mudah_rusak'] = mudahRusak ? '1' : '0';

    try {
      final streamedResponse = await request.send().timeout(ApiConfig.timeout);
      final response = await http.Response.fromStream(streamedResponse);
      final body = _decodeResponse(response);
      return body;
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Perbarui produk (admin) dengan optional upload gambar baru.
  static Future<Map<String, dynamic>> updateProduct({
    required int id,
    required String nama,
    required int harga,
    required int stok,
    required String kategori,
    required String satuanJual,
    required bool tersedia,
    required bool mudahRusak,
    String? deskripsi,
    File? image,
  }) async {
    if (image != null) {
      final request = http.MultipartRequest(
        'PUT',
        Uri.parse('${ApiConfig.baseUrl}/produk/$id'),
      );
      final token = await readAuthToken();
      if (token != null && token.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.headers['Accept'] = 'application/json';

      final stream = http.ByteStream(image.openRead());
      final length = await image.length();
      request.files.add(
        http.MultipartFile(
          'gambar',
          stream,
          length,
          filename: image.path.split('/').last,
        ),
      );

      request.fields['nama'] = nama;
      request.fields['harga'] = harga.toString();
      request.fields['kategori'] = kategori;
      request.fields['stok'] = stok.toString();
      request.fields['tersedia'] = tersedia ? '1' : '0';
      request.fields['deskripsi'] = deskripsi ?? '';
      request.fields['satuan_jual'] = satuanJual;
      request.fields['mudah_rusak'] = mudahRusak ? '1' : '0';
      request.fields['_method'] = 'PUT';

      try {
        final streamedResponse = await request.send().timeout(
          ApiConfig.timeout,
        );
        final response = await http.Response.fromStream(streamedResponse);
        final body = _decodeResponse(response);
        return body;
      } catch (e) {
        throw _handleNetworkError(e);
      }
    }

    return _send('PUT', '/produk/$id', {
      'nama': nama,
      'harga': harga,
      'kategori': kategori,
      'stok': stok,
      'tersedia': tersedia,
      'deskripsi': deskripsi,
      'satuan_jual': satuanJual,
      'mudah_rusak': mudahRusak,
    });
  }

  /// Hapus produk (admin).
  static Future<void> deleteProduct(int id) async {
    await _send('DELETE', '/produk/$id');
  }

  // =========================================================================
  // CHECKOUT & PENGIRIMAN
  // =========================================================================

  static Future<List<Courier>> getCouriers() async {
    try {
      final response = await httpClient
          .get(_uri('/kurir'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      final list = _requireList(data, 'kurir');
      return list
          .map((e) => Courier.fromJson(_requireMap(e, 'kurir')))
          .toList();
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<ShippingStatus> getShippingStatus() async {
    try {
      final response = await httpClient
          .get(_uri('/shipping/status'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _requireMap(_extractData(body), 'status pengiriman');
      final rawConfigured = data['configured'];
      final configured =
          rawConfigured == true ||
          rawConfigured == 1 ||
          '$rawConfigured'.toLowerCase() == 'true';
      final rawCouriers = data['couriers'];
      final couriers = rawCouriers is List
          ? rawCouriers
                .whereType<Map>()
                .map((e) => Courier.fromJson(Map<String, dynamic>.from(e)))
                .where((c) => c.aktif)
                .toList()
          : <Courier>[];
      return ShippingStatus(configured: configured, couriers: couriers);
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<List<ShippingDestination>> searchShippingDestinations(
    String query, {
    int limit = 10,
  }) async {
    try {
      final response = await httpClient
          .get(
            _uri('/shipping/destinations', {
              'search': query.trim(),
              'limit': '$limit',
            }),
            headers: await _headers(),
          )
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final list = _requireList(_extractData(body), 'tujuan pengiriman');
      return list
          .map(
            (e) => ShippingDestination.fromJson(
              _requireMap(e, 'tujuan pengiriman'),
            ),
          )
          .where((destination) => destination.id > 0)
          .toList();
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<DestinationResolution> resolveShippingDestination(
    AdministrativeAddress address, {
    Duration? timeout,
  }) async {
    final response = await _send(
      'POST',
      '/shipping/resolve-destination',
      address.toApiJson(),
      null,
      timeout ?? ApiConfig.timeout,
    );
    final data = _requireMap(_extractData(response), 'tujuan pengiriman');
    return DestinationResolution.fromJson(data);
  }

  static Future<ShippingQuoteResult> getShippingQuotes({
    required int destinationId,
    required List<Map<String, dynamic>> items,
    required List<String> couriers,
  }) async {
    try {
      final response = await _send(
        'POST',
        '/shipping/cost',
        {
          'destination_id': destinationId,
          'items': items,
          if (couriers.isNotEmpty) 'couriers': couriers,
        },
        null,
        ApiConfig.checkoutTimeout,
      );
      final data = _requireMap(_extractData(response), 'ongkos kirim');
      final rawServices = data['services'];
      if (rawServices is! List) {
        throw _invalidResponse('ongkos kirim');
      }
      final services = rawServices
          .whereType<Map>()
          .map((e) => ShippingQuote.fromJson(Map<String, dynamic>.from(e)))
          .where((quote) => quote.service.isNotEmpty && quote.cost >= 0)
          .toList();
      return ShippingQuoteResult(
        weightGram: int.tryParse('${data['weight_gram'] ?? 0}') ?? 0,
        services: services,
      );
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<List<PaymentMethod>> getPaymentMethods() async {
    try {
      final response = await httpClient
          .get(_uri('/metode-pembayaran'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      final list = _requireList(data, 'metode pembayaran');
      return list
          .map(
            (e) => PaymentMethod.fromJson(_requireMap(e, 'metode pembayaran')),
          )
          .toList();
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<Map<String, dynamic>> checkout(
    Map<String, dynamic> payload, {
    String? idempotencyKey,
  }) async {
    final extra = idempotencyKey != null
        ? {'X-Kunci-Idempoten': idempotencyKey}
        : null;
    try {
      final res = await _send(
        'POST',
        '/checkout',
        payload,
        extra,
        ApiConfig.checkoutTimeout,
      );
      return res;
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<List<OrderModel>> getOrders() async {
    try {
      final response = await httpClient
          .get(_uri('/pesanan'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      final list = _requireList(data, 'pesanan');
      return list
          .map((e) => OrderModel.fromJson(_requireMap(e, 'pesanan')))
          .toList();
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<OrderModel> getOrder(int id) async {
    try {
      final response = await httpClient
          .get(_uri('/pesanan/$id'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      return OrderModel.fromJson(_requireMap(data, 'pesanan'));
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// GET /api/pesanan/{id}/tracking.
  static Future<DeliveryTrackingModel> getDeliveryTracking(int id) async {
    try {
      final response = await _send('GET', '/pesanan/$id/tracking');
      final data = _requireMap(_extractData(response), 'tracking pengiriman');
      final tracking = DeliveryTrackingModel.fromJson(data);
      if (tracking.orderId != id || tracking.status.isEmpty) {
        throw _invalidResponse('tracking pengiriman');
      }
      return tracking;
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<OrderModel> updateOrderStatus(int id, String status) async {
    try {
      final res = await _send('PATCH', '/pesanan/$id/status', {
        'status': status,
      });
      final data = _extractData(res);
      return OrderModel.fromJson(_requireMap(data, 'pesanan'));
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// POST /api/pesanan/{id}/selesai
  /// Pelanggan pemilik pesanan mengonfirmasi bahwa pesanan sudah diterima.
  static Future<OrderModel> completeOrder(int id) async {
    try {
      final response = await _send('POST', '/pesanan/$id/selesai');
      final data = _extractData(response);
      return OrderModel.fromJson(_requireMap(data, 'pesanan'));
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Pelanggan mengajukan pembatalan pesanan dengan alasan wajib.
  static Future<OrderModel> requestCancellation(
    int id,
    String reasonCode,
    String? reasonOther,
  ) async {
    try {
      final response = await _send('POST', '/pesanan/$id/ajukan-batal', {
        'reason_code': reasonCode,
        if (reasonCode == 'lainnya' && reasonOther != null)
          'reason_other': reasonOther,
      });
      final data = _extractData(response);
      return OrderModel.fromJson(_requireMap(data, 'pesanan'));
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Pelanggan melakukan konfirmasi akhir pembatalan setelah disetujui admin.
  static Future<OrderModel> confirmCancellation(int id) async {
    try {
      final response = await _send('POST', '/pesanan/$id/konfirmasi-batal');
      final data = _extractData(response);
      return OrderModel.fromJson(_requireMap(data, 'pesanan'));
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Pelanggan menolak pembatalan sehingga pesanan tetap berjalan.
  static Future<OrderModel> rejectCancellation(int id, String reason) async {
    try {
      final response = await _send('POST', '/pesanan/$id/tolak-batal', {
        'reason': reason,
      });
      final data = _extractData(response);
      return OrderModel.fromJson(_requireMap(data, 'pesanan'));
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// Pelanggan menyembunyikan pesanan selesai/dibatalkan dari riwayat.
  static Future<void> deleteOrder(int id) async {
    try {
      await _send('DELETE', '/pesanan/$id');
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<Map<String, dynamic>> getOrderTracking(int id) async {
    try {
      final response = await _send('GET', '/pesanan/$id/lacak');
      final data = _requireMap(_extractData(response), 'pelacakan pesanan');
      return data;
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  /// POST /api/pesanan/{id}/pembayaran
  static Future<OrderModel> confirmPayment(int id, int paymentMethodId) async {
    try {
      final response = await _send('POST', '/pesanan/$id/pembayaran', {
        'payment_method_id': paymentMethodId,
      });
      final data = _extractData(response);
      if (data is! Map) {
        throw const ApiException(
          statusCode: 500,
          message: 'Respons konfirmasi pembayaran tidak valid.',
          errorType: ApiErrorType.other,
        );
      }
      return OrderModel.fromJson(Map<String, dynamic>.from(data));
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<Map<String, dynamic>> getMidtransBanks() async {
    try {
      final response = await httpClient
          .get(_uri('/pembayaran/banks'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      if (data is! Map) {
        throw const ApiException(
          statusCode: 500,
          message: 'Daftar bank tidak dikenali.',
          errorType: ApiErrorType.other,
        );
      }
      final map = Map<String, dynamic>.from(data);
      final list = map['banks'] is List ? map['banks'] as List : const [];
      return {
        'configured': map['configured'] == true,
        'banks': list
            .whereType<Map>()
            .map((item) => BankOption.fromJson(Map<String, dynamic>.from(item)))
            .toList(),
      };
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<PaymentTransactionModel> startMidtransPayment(
    int orderId,
    String bank,
  ) async {
    try {
      final response = await _send(
        'POST',
        '/pesanan/$orderId/pembayaran/midtrans',
        {'bank': bank},
      );
      final data = _extractData(response);
      if (data is! Map || data['payment'] is! Map) {
        throw const ApiException(
          statusCode: 500,
          message: 'Respons instruksi pembayaran tidak valid.',
          errorType: ApiErrorType.other,
        );
      }
      return PaymentTransactionModel.fromJson(
        Map<String, dynamic>.from(data['payment'] as Map),
      );
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<Map<String, dynamic>> getMidtransPayment(int orderId) async {
    try {
      final response = await httpClient
          .get(_uri('/pesanan/$orderId/pembayaran'), headers: await _headers())
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      if (data is! Map) {
        return {'payment': null, 'history': <PaymentTransactionModel>[]};
      }
      final map = Map<String, dynamic>.from(data);
      final paymentData = map['payment'];
      final historyData = map['history'];
      return {
        'payment': paymentData is Map
            ? PaymentTransactionModel.fromJson(
                Map<String, dynamic>.from(paymentData),
              )
            : null,
        'history': historyData is List
            ? historyData
                  .whereType<Map>()
                  .map(
                    (item) => PaymentTransactionModel.fromJson(
                      Map<String, dynamic>.from(item),
                    ),
                  )
                  .toList()
            : const <PaymentTransactionModel>[],
      };
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<Map<String, dynamic>> refreshMidtransPayment(
    int orderId,
  ) async {
    return getMidtransPaymentFromRefresh(orderId);
  }

  static Future<Map<String, dynamic>> getMidtransPaymentFromRefresh(
    int orderId,
  ) async {
    try {
      final response = await _send(
        'POST',
        '/pesanan/$orderId/pembayaran/refresh',
      );
      final data = _extractData(response);
      if (data is! Map) {
        return {'payment': null, 'history': <PaymentTransactionModel>[]};
      }
      final map = Map<String, dynamic>.from(data);
      final paymentData = map['payment'];
      final historyData = map['history'];
      return {
        'payment': paymentData is Map
            ? PaymentTransactionModel.fromJson(
                Map<String, dynamic>.from(paymentData),
              )
            : null,
        'history': historyData is List
            ? historyData
                  .whereType<Map>()
                  .map(
                    (item) => PaymentTransactionModel.fromJson(
                      Map<String, dynamic>.from(item),
                    ),
                  )
                  .toList()
            : const <PaymentTransactionModel>[],
      };
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  // =========================================================================
  // NOTIFIKASI IN-APP (PRD Second Section 4.4)
  // =========================================================================

  static Future<Map<String, dynamic>> getNotifications({
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final response = await httpClient
          .get(
            _uri('/notifications', {
              'page': page.toString(),
              'per_page': perPage.toString(),
            }),
            headers: await _headers(),
          )
          .timeout(ApiConfig.timeout);
      final body = _decodeResponse(response);
      final data = _extractData(body);
      final rawList = _requireList(data, 'notifikasi');
      final notifications = rawList
          .map((e) => NotificationItem.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final unreadCount = int.tryParse('${body['unread_count'] ?? 0}') ?? 0;
      return {
        'notifications': notifications,
        'unread_count': unreadCount,
        'current_page': page,
        'per_page': perPage,
      };
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<void> markNotificationRead(int id) async {
    await _send('PATCH', '/notifications/$id/read');
  }

  static Future<void> markAllNotificationsRead() async {
    await _send('PATCH', '/notifications/read-all');
  }

  // =========================================================================
  // GENERIC HTTP REQUEST DISPATCHER
  // =========================================================================

  static Future<Map<String, dynamic>> _sendMultipart(
    String path, {
    Map<String, String> fields = const {},
    required List<MapEntry<String, PhotoUpload>> files,
  }) async {
    try {
      final request = http.MultipartRequest('POST', _uri(path));
      request.headers.addAll(await _headers(multipart: true));
      request.fields.addAll(fields);
      for (final entry in files) {
        request.files.add(
          http.MultipartFile.fromBytes(
            entry.key,
            entry.value.bytes,
            filename: entry.value.filename,
          ),
        );
      }
      final streamed = await httpClient
          .send(request)
          .timeout(ApiConfig.uploadTimeout);
      final response = await http.Response.fromStream(
        streamed,
      ).timeout(ApiConfig.uploadTimeout);
      return _decodeResponse(response);
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, [
    Map<String, dynamic>? payload,
    Map<String, String>? extraHeaders,
    Duration? timeout,
  ]) async {
    final limit = timeout ?? ApiConfig.timeout;
    try {
      late http.Response response;
      final uri = _uri(path);
      final reqHeaders = await _headers(extraHeaders: extraHeaders);
      final body = payload != null ? jsonEncode(payload) : null;

      switch (method) {
        case 'GET':
          response = await httpClient
              .get(uri, headers: reqHeaders)
              .timeout(limit);
          break;
        case 'POST':
          response = await httpClient
              .post(uri, headers: reqHeaders, body: body)
              .timeout(limit);
          break;
        case 'PUT':
          response = await httpClient
              .put(uri, headers: reqHeaders, body: body)
              .timeout(limit);
          break;
        case 'PATCH':
          response = await httpClient
              .patch(uri, headers: reqHeaders, body: body)
              .timeout(limit);
          break;
        case 'DELETE':
          response = await httpClient
              .delete(uri, headers: reqHeaders)
              .timeout(limit);
          break;
        default:
          throw const ApiException(
            statusCode: 405,
            message: 'Metode HTTP tidak didukung.',
            errorType: ApiErrorType.other,
          );
      }

      final notifyUnauthorized =
          path != '/auth/login' &&
          path != '/auth/register' &&
          path != '/auth/logout';
      return _decodeResponse(response, notifyUnauthorized: notifyUnauthorized);
    } catch (e) {
      throw _handleNetworkError(e);
    }
  }

  static Future<List<Map<String, dynamic>>> getAddresses() async {
    final decoded = await _send('GET', '/addresses');
    final raw = decoded['data'] as List<dynamic>? ?? [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  static Future<Map<String, dynamic>> createAddress({
    required String label,
    required String alamat,
    required double latitude,
    required double longitude,
    String? village,
    String? district,
    String? city,
    String? province,
    String? postalCode,
    int? destinationId,
    String? destinationLabel,
  }) async {
    final decoded = await _send('POST', '/addresses', {
      'label': label,
      'alamat': alamat,
      'latitude': latitude,
      'longitude': longitude,
      'village': ?_nonEmpty(village),
      'district': ?_nonEmpty(district),
      'city': ?_nonEmpty(city),
      'province': ?_nonEmpty(province),
      'postal_code': ?_nonEmpty(postalCode),
      'destination_id': ?destinationId,
      'destination_label': ?_nonEmpty(destinationLabel),
    });
    return Map<String, dynamic>.from(decoded['data'] as Map);
  }

  static String? _nonEmpty(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  static Future<void> deleteAddress(int id) async {
    await _send('DELETE', '/addresses/$id');
  }
}

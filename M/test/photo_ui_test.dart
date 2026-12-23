import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokotani/core/theme/app_theme.dart';
import 'package:tokotani/models/order.dart';
import 'package:tokotani/models/payment_method.dart';
import 'package:tokotani/models/photo_upload.dart';
import 'package:tokotani/pages/order_detail_page.dart';
import 'package:tokotani/pages/profile_page.dart';
import 'package:tokotani/providers/auth_provider.dart';
import 'package:tokotani/providers/navigation_provider.dart';
import 'package:tokotani/providers/order_provider.dart';
import 'package:tokotani/providers/payment_provider.dart';
import 'package:tokotani/providers/theme_provider.dart';
import 'package:tokotani/services/api_service.dart';
import 'package:tokotani/services/photo_service.dart';
import 'package:tokotani/widgets/order_documentation_image.dart';
import 'package:tokotani/widgets/profil/profil_page.dart';

class FakePhotoSelector implements PhotoSelector {
  FakePhotoSelector({this.photos = const [], this.error});

  List<PhotoUpload> photos;
  Object? error;
  int calls = 0;
  PhotoOrigin? lastOrigin;
  int? lastLimit;

  @override
  Future<List<PhotoUpload>> pickAndPrepare(
    PhotoOrigin origin, {
    int limit = 1,
  }) async {
    calls++;
    lastOrigin = origin;
    lastLimit = limit;
    if (error != null) throw error!;
    return photos.take(limit).toList();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final pngBytes = img.encodePng(img.Image(width: 2, height: 2));
  final jpgBytes = img.encodeJpg(img.Image(width: 2, height: 2));

  PhotoUpload photo(
    String filename, {
    List<int>? bytes,
    String mime = 'image/png',
  }) {
    return PhotoUpload(
      bytes: Uint8List.fromList(bytes ?? pngBytes),
      filename: filename,
      mimeType: mime,
    );
  }

  http.Response jsonResponse(Object body, {int statusCode = 200}) {
    return http.Response(
      jsonEncode(body),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  String header(http.BaseRequest request, String name) {
    return request.headers.entries
        .firstWhere((entry) => entry.key.toLowerCase() == name.toLowerCase())
        .value;
  }

  int countOccurrences(String source, String pattern) {
    var count = 0;
    var index = source.indexOf(pattern);
    while (index != -1) {
      count++;
      index = source.indexOf(pattern, index + pattern.length);
    }
    return count;
  }

  Map<String, dynamic> userJson({int id = 7, String? avatarUrl}) {
    return {
      'id': id,
      'name': 'Siti Tani',
      'email': 'siti@example.test',
      'avatar_url': avatarUrl,
    };
  }

  Map<String, dynamic> docJson(
    int id, {
    int orderId = 21,
    String filename = 'foto.jpg',
    String mime = 'image/jpeg',
    int size = 2048,
  }) {
    return {
      'id': id,
      'order_id': orderId,
      'user_id': 7,
      'original_filename': filename,
      'mime_type': mime,
      'file_size': size,
      'description': null,
      'file_url': 'http://localhost/api/pesanan/$orderId/dokumentasi/$id/file',
    };
  }

  Map<String, dynamic> orderJson(String status) {
    return {
      'id': 21,
      'nama_penerima': 'Penerima Uji',
      'alamat_penerima': 'Alamat Uji',
      'kurir_id': 1,
      'payment_method_id': 1,
      'payment_method': {'id': 1, 'nama': 'Transfer Bank', 'aktif': true},
      'subtotal': 20000,
      'ongkir': 5000,
      'total_harga': 25000,
      'status': status,
      'tanggal_antar': '2026-12-22',
      'items': const [],
    };
  }

  OrderModel initialOrder(String status) {
    return OrderModel(
      id: 21,
      namaPenerima: 'Penerima Uji',
      alamatPenerima: 'Alamat Uji',
      kurirId: 1,
      paymentMethodId: 1,
      paymentMethod: const PaymentMethod(
        id: 1,
        nama: 'Transfer Bank',
        aktif: true,
      ),
      subtotal: 20000,
      ongkir: 5000,
      totalHarga: 25000,
      status: status,
      tanggalAntar: '2026-12-22',
    );
  }

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<AuthProvider> pumpProfile(
    WidgetTester tester, {
    required MockClient client,
    required PhotoSelector selector,
  }) async {
    ApiService.httpClient = client;
    final auth = AuthProvider();
    await auth.initialize();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => auth),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<NavigationProvider>(
            create: (_) => NavigationProvider(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ProfilePage(photoSelector: selector),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  Future<AuthProvider> pumpActiveProfile(
    WidgetTester tester, {
    required MockClient client,
    required PhotoSelector selector,
  }) async {
    ApiService.httpClient = client;
    final auth = AuthProvider();
    await auth.initialize();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => auth),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
          ChangeNotifierProvider<NavigationProvider>(
            create: (_) => NavigationProvider(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: ProfilPage(photoSelector: selector),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  Future<void> pumpOrderDetail(
    WidgetTester tester, {
    required MockClient client,
    required String status,
    required PhotoSelector selector,
    required DocumentationFileLoader documentationLoader,
  }) async {
    ApiService.httpClient = client;
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<OrderProvider>(create: (_) => OrderProvider()),
          ChangeNotifierProvider<PaymentProvider>(
            create: (_) => PaymentProvider(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: OrderDetailPage(
            orderId: 21,
            initialOrder: initialOrder(status),
            photoSelector: selector,
            documentationLoader: documentationLoader,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ApiService.onUnauthorized = null;
    ApiService.resetUnauthorizedGuard();
    ApiService.authTokenReader = () async => 'token-ui';
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
    ApiService.onUnauthorized = null;
  });

  group('ProfilePage foto profil', () {
    testWidgets(
      'memilih galeri, membatalkan pratinjau, lalu menyimpan avatar',
      (tester) async {
        var avatarUploads = 0;
        late http.Request uploadRequest;
        late String uploadBody;
        String? currentAvatar;
        ApiService.httpClient = MockClient((request) async {
          if (request.method == 'GET' && request.url.path == '/api/auth/me') {
            return jsonResponse({
              'status': 'sukses',
              'data': {'user': userJson(avatarUrl: currentAvatar)},
            });
          }
          if (request.method == 'POST' &&
              request.url.path == '/api/profile/avatar') {
            avatarUploads++;
            uploadRequest = request;
            uploadBody = latin1.decode(request.bodyBytes);
            currentAvatar = '/storage/avatars/7/baru.png';
            return jsonResponse({
              'status': 'sukses',
              'data': {'user': userJson(avatarUrl: currentAvatar)},
            });
          }
          fail('Unexpected request ${request.method} ${request.url.path}');
        });
        final selector = FakePhotoSelector(photos: [photo('avatar.png')]);

        final auth = await pumpProfile(
          tester,
          client: ApiService.httpClient as MockClient,
          selector: selector,
        );

        expect(find.text('Tambah Foto Profil'), findsOneWidget);
        expect(find.byKey(const Key('profile-avatar-delete')), findsNothing);
        expect(auth.avatarUrl, isNull);

        await tester.tap(find.byKey(const Key('profile-avatar-edit')));
        await tester.pumpAndSettle();
        expect(find.text('Perbarui Foto Profil'), findsOneWidget);
        expect(find.text('Kamera'), findsOneWidget);
        expect(find.text('Galeri'), findsOneWidget);

        await tester.tap(find.byKey(const Key('photo-source-gallery')));
        await tester.pumpAndSettle();

        expect(selector.calls, 1);
        expect(selector.lastOrigin, PhotoOrigin.gallery);
        expect(selector.lastLimit, 1);
        expect(find.text('Pratinjau Foto Profil'), findsOneWidget);
        expect(find.text('avatar.png'), findsOneWidget);
        expect(find.text('Simpan Foto'), findsOneWidget);
        expect(find.byKey(const Key('avatar-crop-preview')), findsOneWidget);
        expect(find.byKey(const Key('avatar-crop-zoom')), findsOneWidget);
        expect(find.text('1:1 · 512px'), findsOneWidget);

        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();
        expect(avatarUploads, 0);
        expect(find.text('Pratinjau Foto Profil'), findsNothing);
        expect(find.text('Tambah Foto Profil'), findsOneWidget);

        await tester.tap(find.byKey(const Key('profile-avatar-edit')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('photo-source-gallery')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('photo-preview-confirm')));
        await tester.pumpAndSettle();

        expect(selector.calls, 2);
        expect(avatarUploads, 1);
        expect(uploadRequest.method, 'POST');
        expect(header(uploadRequest, 'authorization'), 'Bearer token-ui');
        expect(
          header(uploadRequest, 'content-type'),
          startsWith('multipart/form-data; boundary='),
        );
        expect(countOccurrences(uploadBody, 'name="avatar"'), 1);
        expect(uploadBody, contains('filename="avatar.jpg"'));
        expect(auth.avatarUrl, '/storage/avatars/7/baru.png');
        expect(find.text('Foto profil berhasil diperbarui.'), findsOneWidget);
        expect(find.text('Ganti Foto'), findsOneWidget);
        expect(find.text('Hapus Foto'), findsOneWidget);
      },
    );

    testWidgets('menghapus foto profil setelah konfirmasi', (tester) async {
      var deleteCalls = 0;
      late http.Request deleteRequest;
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return jsonResponse({
            'status': 'sukses',
            'data': {
              'user': userJson(avatarUrl: '/storage/avatars/7/lama.png'),
            },
          });
        }
        if (request.method == 'DELETE' &&
            request.url.path == '/api/profile/avatar') {
          deleteCalls++;
          deleteRequest = request;
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: null)},
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });
      final selector = FakePhotoSelector();

      await pumpProfile(
        tester,
        client: ApiService.httpClient as MockClient,
        selector: selector,
      );

      expect(find.text('Ganti Foto'), findsOneWidget);
      expect(find.byKey(const Key('profile-avatar-delete')), findsOneWidget);

      await tester.tap(find.byKey(const Key('profile-avatar-delete')));
      await tester.pumpAndSettle();
      expect(find.text('Hapus foto profil?'), findsOneWidget);
      expect(
        find.text(
          'Foto profil akan dihapus dan diganti dengan inisial nama Anda.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(deleteCalls, 1);
      expect(deleteRequest.method, 'DELETE');
      expect(header(deleteRequest, 'authorization'), 'Bearer token-ui');
      expect(find.text('Foto profil berhasil dihapus.'), findsOneWidget);
      expect(find.text('Tambah Foto Profil'), findsOneWidget);
      expect(find.byKey(const Key('profile-avatar-delete')), findsNothing);
    });

    testWidgets('menampilkan panduan izin saat kamera dinonaktifkan', (
      tester,
    ) async {
      var avatarUploads = 0;
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: null)},
          });
        }
        avatarUploads++;
        fail('Avatar upload should not be called');
      });
      final selector = FakePhotoSelector(
        error: const PhotoException(
          PhotoErrorKind.permanentlyDenied,
          'Izin kamera dinonaktifkan. Aktifkan melalui Pengaturan perangkat.',
        ),
      );

      await pumpProfile(
        tester,
        client: ApiService.httpClient as MockClient,
        selector: selector,
      );

      await tester.tap(find.byKey(const Key('profile-avatar-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('photo-source-camera')));
      await tester.pumpAndSettle();

      expect(selector.calls, 1);
      expect(selector.lastOrigin, PhotoOrigin.camera);
      expect(find.text('Izin Dinonaktifkan'), findsOneWidget);
      expect(
        find.text(
          'Izin kamera dinonaktifkan. Aktifkan melalui Pengaturan perangkat.',
        ),
        findsOneWidget,
      );
      expect(find.text('Mengerti'), findsOneWidget);
      expect(find.text('Pratinjau Foto Profil'), findsNothing);
      expect(avatarUploads, 0);

      await tester.tap(find.text('Mengerti'));
      await tester.pumpAndSettle();
      expect(find.text('Izin Dinonaktifkan'), findsNothing);
    });

    testWidgets('tidak overflow pada layar 360x640 dengan avatar', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      ApiService.httpClient = MockClient((request) async {
        return jsonResponse({
          'status': 'sukses',
          'data': {'user': userJson(avatarUrl: '/storage/avatars/7/lama.png')},
        });
      });

      await pumpProfile(
        tester,
        client: ApiService.httpClient as MockClient,
        selector: FakePhotoSelector(),
      );

      expect(find.text('Ganti Foto'), findsOneWidget);
      expect(find.text('Hapus Foto'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('ProfilPage aktif', () {
    testWidgets('mengunggah avatar dari galeri di halaman profil utama', (
      tester,
    ) async {
      var avatarUploads = 0;
      String? currentAvatar;
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: currentAvatar)},
          });
        }
        if (request.method == 'GET' && request.url.path == '/api/addresses') {
          return jsonResponse({'status': 'sukses', 'data': const []});
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/profile/avatar') {
          avatarUploads++;
          currentAvatar = '/storage/avatars/7/baru.png';
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: currentAvatar)},
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });
      final selector = FakePhotoSelector(photos: [photo('avatar.png')]);

      final auth = await pumpActiveProfile(
        tester,
        client: ApiService.httpClient as MockClient,
        selector: selector,
      );

      await tester.tap(find.byKey(const Key('active-profile-avatar-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pilih / Ubah Foto Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('photo-source-gallery')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('photo-preview-confirm')));
      await tester.pumpAndSettle();

      expect(selector.lastOrigin, PhotoOrigin.gallery);
      expect(selector.lastLimit, 1);
      expect(avatarUploads, 1);
      expect(auth.avatarUrl, '/storage/avatars/7/baru.png');
      expect(find.text('Foto profil berhasil diperbarui.'), findsOneWidget);
    });

    testWidgets('menghapus avatar dari halaman profil utama', (tester) async {
      var deleteCalls = 0;
      String? currentAvatar = '/storage/avatars/7/lama.png';
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: currentAvatar)},
          });
        }
        if (request.method == 'GET' && request.url.path == '/api/addresses') {
          return jsonResponse({'status': 'sukses', 'data': const []});
        }
        if (request.method == 'DELETE' &&
            request.url.path == '/api/profile/avatar') {
          deleteCalls++;
          currentAvatar = null;
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: currentAvatar)},
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });

      final auth = await pumpActiveProfile(
        tester,
        client: ApiService.httpClient as MockClient,
        selector: FakePhotoSelector(),
      );

      await tester.tap(find.byKey(const Key('active-profile-avatar-edit')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus Foto Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Hapus foto profil?'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();

      expect(deleteCalls, 1);
      expect(auth.avatarUrl, isNull);
      expect(find.text('Foto profil berhasil dihapus.'), findsOneWidget);
      expect(
        find.byKey(const Key('active-profile-avatar-edit')),
        findsOneWidget,
      );
    });
  });

  group('OrderDetailPage dokumentasi', () {
    testWidgets(
      'menampilkan dokumentasi privat dan membuka viewer terautentikasi',
      (tester) async {
        final calls = <String>[];
        final requests = <http.BaseRequest>[];
        final client = MockClient((request) async {
          requests.add(request);
          calls.add('${request.method} ${request.url.path}');
          if (request.url.path.endsWith('/pesanan/21/dokumentasi')) {
            return jsonResponse({
              'status': 'sukses',
              'data': [
                docJson(
                  31,
                  filename: 'bukti-panen.png',
                  mime: 'image/png',
                  size: 2048,
                ),
              ],
            });
          }
          if (request.url.path.endsWith('/pesanan/21/pembayaran')) {
            return jsonResponse({
              'status': 'sukses',
              'data': {'payment': null, 'history': const []},
            });
          }
          if (request.url.path.endsWith('/pesanan/21')) {
            return jsonResponse({
              'status': 'sukses',
              'data': orderJson('diproses'),
            });
          }
          fail('Unexpected request ${request.method} ${request.url.path}');
        });
        final loaded = <String>[];
        final selector = FakePhotoSelector();

        await pumpOrderDetail(
          tester,
          client: client,
          status: 'diproses',
          selector: selector,
          documentationLoader: (orderId, documentationId) async {
            loaded.add('$orderId/$documentationId');
            return pngBytes;
          },
        );

        await scrollTo(tester, find.text('Dokumentasi Pesanan'));
        await scrollTo(
          tester,
          find.byKey(const ValueKey('documentation-thumb-31')),
        );

        expect(find.text('Dokumentasi Pesanan'), findsOneWidget);
        expect(
          find.text('1/5 foto · JPG, PNG, atau WebP, maks. 5 MB per foto.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('documentation-thumb-31')),
          findsOneWidget,
        );
        final thumbnail = find.byKey(const ValueKey('documentation-thumb-31'));
        final thumbnailSize = tester.getSize(thumbnail);
        final imageWidget = tester.widget<Image>(
          find.descendant(of: thumbnail, matching: find.byType(Image)).first,
        );
        expect(imageWidget.image, isA<ResizeImage>());
        expect(
          (imageWidget.image as ResizeImage).width,
          (thumbnailSize.width * tester.view.devicePixelRatio).ceil(),
        );
        expect(loaded, ['21/31']);
        final docsRequest = requests.firstWhere(
          (request) => request.url.path.endsWith('/pesanan/21/dokumentasi'),
        );
        expect(header(docsRequest, 'authorization'), 'Bearer token-ui');

        await tester.tap(find.byKey(const ValueKey('documentation-thumb-31')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const ValueKey('documentation-viewer-31')),
          findsOneWidget,
        );
        expect(find.byType(InteractiveViewer), findsOneWidget);
        expect(find.text('bukti-panen.png'), findsWidgets);
        expect(find.text('2 KB'), findsOneWidget);
        expect(loaded, ['21/31', '21/31']);
        final requestedPaths = requests
            .map((request) => request.url.path)
            .toList();
        expect(requestedPaths.any((path) => path.endsWith('/file')), isFalse);
        expect(
          requestedPaths.any((path) => path.contains('/storage/')),
          isFalse,
        );
        expect(selector.calls, 0);
      },
    );

    testWidgets('mengunggah dua foto galeri dengan pratinjau multi-halaman', (
      tester,
    ) async {
      var postCalls = 0;
      late http.Request postRequest;
      late String postBody;
      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/pesanan/21/dokumentasi')) {
          return jsonResponse({
            'status': 'sukses',
            'data': const [],
            'meta': {'total': 0},
          });
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/pesanan/21/dokumentasi')) {
          postCalls++;
          postRequest = request;
          postBody = latin1.decode(request.bodyBytes);
          return jsonResponse({
            'status': 'sukses',
            'data': {
              'documentations': [
                docJson(41, filename: 'satu.png', mime: 'image/png'),
                docJson(42, filename: 'dua.jpg'),
              ],
            },
          }, statusCode: 201);
        }
        if (request.url.path.endsWith('/pesanan/21/pembayaran')) {
          return jsonResponse({
            'status': 'sukses',
            'data': {'payment': null, 'history': const []},
          });
        }
        if (request.url.path.endsWith('/pesanan/21')) {
          return jsonResponse({
            'status': 'sukses',
            'data': orderJson('diproses'),
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });
      final selector = FakePhotoSelector(
        photos: [
          photo('satu.png'),
          photo('dua.jpg', bytes: jpgBytes, mime: 'image/jpeg'),
        ],
      );

      await pumpOrderDetail(
        tester,
        client: client,
        status: 'diproses',
        selector: selector,
        documentationLoader: (orderId, documentationId) async => pngBytes,
      );

      await scrollTo(tester, find.text('Tambah Foto Dokumentasi'));
      expect(
        find.text('0/5 foto · JPG, PNG, atau WebP, maks. 5 MB per foto.'),
        findsOneWidget,
      );

      await tester.tap(find.text('Tambah Foto Dokumentasi'));
      await tester.pumpAndSettle();
      expect(find.text('Tambah Foto Dokumentasi (maks. 5)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('photo-source-gallery')));
      await tester.pumpAndSettle();

      expect(selector.calls, 1);
      expect(selector.lastOrigin, PhotoOrigin.gallery);
      expect(selector.lastLimit, 5);
      expect(find.text('Pratinjau 2 Foto'), findsOneWidget);
      expect(find.text('1/2'), findsOneWidget);
      expect(find.text('satu.png'), findsOneWidget);
      expect(find.text('Unggah 2 Foto'), findsOneWidget);
      expect(postCalls, 0);

      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await tester.pumpAndSettle();
      expect(find.text('2/2'), findsOneWidget);
      expect(find.text('dua.jpg'), findsOneWidget);

      await tester.tap(find.byKey(const Key('photo-preview-confirm')));
      await tester.pumpAndSettle();

      expect(postCalls, 1);
      expect(postRequest.method, 'POST');
      expect(header(postRequest, 'authorization'), 'Bearer token-ui');
      expect(countOccurrences(postBody, 'name="photos[]"'), 2);
      expect(postBody, contains('filename="satu.png"'));
      expect(postBody, contains('filename="dua.jpg"'));
      expect(
        find.text('2 foto dokumentasi berhasil diunggah.'),
        findsOneWidget,
      );

      await scrollTo(
        tester,
        find.byKey(const ValueKey('documentation-thumb-41')),
      );
      expect(
        find.byKey(const ValueKey('documentation-thumb-41')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('documentation-thumb-42')),
        findsOneWidget,
      );
      expect(
        find.text('2/5 foto · JPG, PNG, atau WebP, maks. 5 MB per foto.'),
        findsOneWidget,
      );
    });

    testWidgets('menampilkan batas lima foto tanpa tombol unggah', (
      tester,
    ) async {
      final docs = [for (var id = 51; id <= 55; id++) docJson(id)];
      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/pesanan/21/dokumentasi')) {
          return jsonResponse({
            'status': 'sukses',
            'data': docs,
            'meta': {'total': 5},
          });
        }
        if (request.url.path.endsWith('/pesanan/21/pembayaran')) {
          return jsonResponse({
            'status': 'sukses',
            'data': {'payment': null, 'history': const []},
          });
        }
        if (request.url.path.endsWith('/pesanan/21')) {
          return jsonResponse({
            'status': 'sukses',
            'data': orderJson('diproses'),
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });
      final selector = FakePhotoSelector(photos: [photo('baru.png')]);

      await pumpOrderDetail(
        tester,
        client: client,
        status: 'diproses',
        selector: selector,
        documentationLoader: (orderId, documentationId) async => pngBytes,
      );

      await scrollTo(
        tester,
        find.text('Batas maksimal 5 foto dokumentasi telah tercapai.'),
      );

      expect(
        find.text('Batas maksimal 5 foto dokumentasi telah tercapai.'),
        findsOneWidget,
      );
      expect(find.text('Tambah Foto Dokumentasi'), findsNothing);
      for (var id = 51; id <= 55; id++) {
        expect(find.byKey(ValueKey('documentation-thumb-$id')), findsOneWidget);
      }
      expect(selector.calls, 0);
    });

    testWidgets('menonaktifkan unggah sebelum pembayaran terkonfirmasi', (
      tester,
    ) async {
      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/pesanan/21/dokumentasi')) {
          return jsonResponse({'status': 'sukses', 'data': const []});
        }
        if (request.url.path.endsWith('/pesanan/21/pembayaran')) {
          return jsonResponse({
            'status': 'sukses',
            'data': {'payment': null, 'history': const []},
          });
        }
        if (request.url.path.endsWith('/pesanan/21')) {
          return jsonResponse({
            'status': 'sukses',
            'data': orderJson('menunggu_pembayaran'),
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });

      await pumpOrderDetail(
        tester,
        client: client,
        status: 'menunggu_pembayaran',
        selector: FakePhotoSelector(photos: [photo('baru.png')]),
        documentationLoader: (orderId, documentationId) async => pngBytes,
      );

      const lockedMessage =
          'Dokumentasi dapat diunggah setelah pembayaran dikonfirmasi dan selama pesanan belum dibatalkan.';
      await scrollTo(tester, find.text(lockedMessage));

      expect(find.text(lockedMessage), findsOneWidget);
      expect(
        find.text('Belum ada foto dokumentasi untuk pesanan ini.'),
        findsOneWidget,
      );
      expect(find.text('Tambah Foto Dokumentasi'), findsNothing);
    });

    testWidgets('menampilkan galat muat dokumentasi lalu mencoba lagi', (
      tester,
    ) async {
      var failDocs = true;
      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/pesanan/21/dokumentasi')) {
          if (failDocs) {
            return jsonResponse({
              'status': 'gagal',
              'code': 500,
              'message': 'Dokumentasi gagal dimuat dari server.',
            }, statusCode: 500);
          }
          return jsonResponse({
            'status': 'sukses',
            'data': [docJson(61)],
          });
        }
        if (request.url.path.endsWith('/pesanan/21/pembayaran')) {
          return jsonResponse({
            'status': 'sukses',
            'data': {'payment': null, 'history': const []},
          });
        }
        if (request.url.path.endsWith('/pesanan/21')) {
          return jsonResponse({
            'status': 'sukses',
            'data': orderJson('diproses'),
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });

      await pumpOrderDetail(
        tester,
        client: client,
        status: 'diproses',
        selector: FakePhotoSelector(),
        documentationLoader: (orderId, documentationId) async => pngBytes,
      );

      await scrollTo(tester, find.text('Coba Lagi'));
      expect(find.text('Dokumentasi gagal dimuat'), findsOneWidget);
      expect(
        find.text('Dokumentasi gagal dimuat dari server.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Muat ulang daftar dokumentasi sebelum mengunggah foto baru.',
        ),
        findsOneWidget,
      );
      expect(find.text('Tambah Foto Dokumentasi'), findsNothing);

      failDocs = false;
      await tester.tap(find.text('Coba Lagi'));
      await tester.pumpAndSettle();

      await scrollTo(
        tester,
        find.byKey(const ValueKey('documentation-thumb-61')),
      );
      expect(find.text('Dokumentasi gagal dimuat'), findsNothing);
      expect(
        find.text(
          'Muat ulang daftar dokumentasi sebelum mengunggah foto baru.',
        ),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('documentation-thumb-61')),
        findsOneWidget,
      );
      expect(find.text('Tambah Foto Dokumentasi'), findsOneWidget);
    });

    testWidgets('menampilkan pesan server saat unggah dokumentasi gagal', (
      tester,
    ) async {
      var postCalls = 0;
      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/pesanan/21/dokumentasi')) {
          return jsonResponse({'status': 'sukses', 'data': const []});
        }
        if (request.method == 'POST' &&
            request.url.path.endsWith('/pesanan/21/dokumentasi')) {
          postCalls++;
          return jsonResponse({
            'status': 'gagal',
            'code': 422,
            'message': 'Batas maksimal 5 foto dokumentasi per pesanan.',
          }, statusCode: 422);
        }
        if (request.url.path.endsWith('/pesanan/21/pembayaran')) {
          return jsonResponse({
            'status': 'sukses',
            'data': {'payment': null, 'history': const []},
          });
        }
        if (request.url.path.endsWith('/pesanan/21')) {
          return jsonResponse({
            'status': 'sukses',
            'data': orderJson('diproses'),
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });
      final selector = FakePhotoSelector(photos: [photo('gagal.png')]);

      await pumpOrderDetail(
        tester,
        client: client,
        status: 'diproses',
        selector: selector,
        documentationLoader: (orderId, documentationId) async => pngBytes,
      );

      await scrollTo(tester, find.text('Tambah Foto Dokumentasi'));
      await tester.tap(find.text('Tambah Foto Dokumentasi'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('photo-source-camera')));
      await tester.pumpAndSettle();

      expect(selector.lastOrigin, PhotoOrigin.camera);
      expect(find.text('Pratinjau Dokumentasi'), findsOneWidget);
      expect(find.text('Unggah Foto'), findsOneWidget);

      await tester.tap(find.byKey(const Key('photo-preview-confirm')));
      await tester.pumpAndSettle();

      expect(postCalls, 1);
      expect(
        find.text('Batas maksimal 5 foto dokumentasi per pesanan.'),
        findsOneWidget,
      );
      expect(
        find.text('0/5 foto · JPG, PNG, atau WebP, maks. 5 MB per foto.'),
        findsOneWidget,
      );
      expect(find.text('Tambah Foto Dokumentasi'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('documentation-thumb-41')),
        findsNothing,
      );
    });

    testWidgets('tidak overflow pada layar 360x640 dengan lima dokumentasi', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final client = MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path.endsWith('/pesanan/21/dokumentasi')) {
          return jsonResponse({
            'status': 'sukses',
            'data': [for (var id = 51; id <= 55; id++) docJson(id)],
          });
        }
        if (request.url.path.endsWith('/pesanan/21/pembayaran')) {
          return jsonResponse({
            'status': 'sukses',
            'data': {'payment': null, 'history': const []},
          });
        }
        if (request.url.path.endsWith('/pesanan/21')) {
          return jsonResponse({
            'status': 'sukses',
            'data': orderJson('diproses'),
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });

      await pumpOrderDetail(
        tester,
        client: client,
        status: 'diproses',
        selector: FakePhotoSelector(),
        documentationLoader: (orderId, documentationId) async => pngBytes,
      );

      await scrollTo(
        tester,
        find.text('Batas maksimal 5 foto dokumentasi telah tercapai.'),
      );

      expect(
        find.text('Batas maksimal 5 foto dokumentasi telah tercapai.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}

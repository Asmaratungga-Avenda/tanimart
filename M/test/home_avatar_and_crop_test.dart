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
import 'package:tokotani/models/photo_upload.dart';
import 'package:tokotani/pages/home_page.dart';
import 'package:tokotani/providers/auth_provider.dart';
import 'package:tokotani/providers/cart_provider.dart';
import 'package:tokotani/providers/navigation_provider.dart';
import 'package:tokotani/providers/notification_provider.dart';
import 'package:tokotani/providers/product_provider.dart';
import 'package:tokotani/providers/theme_provider.dart';
import 'package:tokotani/services/api_service.dart';
import 'package:tokotani/widgets/product/product_image.dart';
import 'package:tokotani/widgets/photo_crop_dialog.dart';

http.Response _json(Object body, [int statusCode = 200]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    ApiService.onUnauthorized = null;
    ApiService.resetUnauthorizedGuard();
    ApiService.authTokenReader = () async => 'token-test';
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
    ApiService.onUnauthorized = null;
  });

  group('cropAvatarToSquare', () {
    test('menghasilkan JPEG persegi 512x512 dari foto non-persegi', () {
      final source = img.Image(width: 80, height: 40);
      img.fill(source, color: img.ColorRgb8(40, 180, 90));
      final bytes = Uint8List.fromList(img.encodePng(source));

      final output = cropAvatarToSquare(
        bytes: bytes,
        scale: 1,
        offset: Offset.zero,
        viewportSize: 280,
      );

      final decoded = img.decodeImage(output);
      expect(decoded, isNotNull);
      expect(decoded!.width, avatarCropOutputSize);
      expect(decoded.height, avatarCropOutputSize);
      expect(output.sublist(0, 3), [0xFF, 0xD8, 0xFF]);
    });

    test('geseran dan zoom mengubah area sumber yang dipotong', () {
      // Kiri merah, kanan biru. Sisi pendek 20 px.
      final source = img.Image(width: 40, height: 20);
      for (var y = 0; y < source.height; y++) {
        for (var x = 0; x < source.width; x++) {
          final color = x < 20
              ? img.ColorRgb8(230, 20, 20)
              : img.ColorRgb8(20, 20, 230);
          source.setPixel(x, y, color);
        }
      }
      final bytes = Uint8List.fromList(img.encodePng(source));

      final zoomedAndPanned = img.decodeImage(
        cropAvatarToSquare(
          bytes: bytes,
          scale: 2,
          offset: const Offset(140, 0),
          viewportSize: 280,
        ),
      )!;
      final pixel = zoomedAndPanned.getPixel(256, 256);
      expect(pixel.r, greaterThan(150));
      expect(pixel.b, lessThan(110));
    });
  });

  group('Beranda menampilkan foto profil', () {
    Future<void> pumpHome(WidgetTester tester, MockClient client) async {
      ApiService.httpClient = client;
      final auth = AuthProvider();
      await auth.initialize();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => NavigationProvider()),
            ChangeNotifierProvider(create: (_) => ProductProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const HomePage()),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('avatar dari AuthProvider tampil di header beranda', (
      tester,
    ) async {
      ApiService.httpClient = MockClient((request) async {
        if (request.url.path == '/api/auth/me') {
          return _json({
            'status': 'sukses',
            'data': {
              'user': {
                'id': 7,
                'name': 'Siti Tani',
                'email': 'siti@example.test',
                'avatar_url': '/storage/avatars/7/foto.jpg',
              },
            },
          });
        }
        return _json({'status': 'sukses', 'data': const []});
      });
      final auth = AuthProvider();
      await auth.initialize();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => NavigationProvider()),
            ChangeNotifierProvider(create: (_) => ProductProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const HomePage()),
        ),
      );
      await tester.pumpAndSettle();

      final avatarBox = find.byKey(const Key('home-account-avatar'));
      expect(avatarBox, findsOneWidget);
      final image = tester.widget<ProductImage>(
        find.descendant(of: avatarBox, matching: find.byType(ProductImage)),
      );
      expect(image.url, isNotNull);
      expect(image.url, contains('/storage/avatars/7/foto.jpg'));
    });

    testWidgets('avatar beranda ikut berubah setelah updateAvatar', (
      tester,
    ) async {
      String? currentAvatar = '/storage/avatars/7/lama.jpg';
      ApiService.httpClient = MockClient((request) async {
        if (request.url.path == '/api/auth/me') {
          return _json({
            'status': 'sukses',
            'data': {
              'user': {
                'id': 7,
                'name': 'Siti Tani',
                'email': 'siti@example.test',
                'avatar_url': currentAvatar,
              },
            },
          });
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/profile/avatar') {
          currentAvatar = '/storage/avatars/7/baru.jpg';
          return _json({
            'status': 'sukses',
            'data': {
              'user': {
                'id': 7,
                'name': 'Siti Tani',
                'email': 'siti@example.test',
                'avatar_url': currentAvatar,
              },
            },
          });
        }
        return _json({'status': 'sukses', 'data': const []});
      });
      final auth = AuthProvider();
      await auth.initialize();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider(create: (_) => ThemeProvider()),
            ChangeNotifierProvider(create: (_) => NavigationProvider()),
            ChangeNotifierProvider(create: (_) => ProductProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => NotificationProvider()),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const HomePage()),
        ),
      );
      await tester.pumpAndSettle();

      final png = img.encodePng(img.Image(width: 4, height: 4));
      final error = await auth.updateAvatar(
        PhotoUpload(
          bytes: Uint8List.fromList(png),
          filename: 'avatar.jpg',
          mimeType: 'image/jpeg',
        ),
      );
      expect(error, isNull);
      await tester.pumpAndSettle();

      final image = tester.widget<ProductImage>(
        find.descendant(
          of: find.byKey(const Key('home-account-avatar')),
          matching: find.byType(ProductImage),
        ),
      );
      expect(image.url, contains('/storage/avatars/7/baru.jpg'));
    });

    testWidgets('menampilkan inisial saat avatar belum diatur', (
      tester,
    ) async {
      await pumpHome(
        tester,
        MockClient((request) async {
          if (request.url.path == '/api/auth/me') {
            return _json({
              'status': 'sukses',
              'data': {
                'user': {
                  'id': 7,
                  'name': 'Siti Tani',
                  'email': 'siti@example.test',
                  'avatar_url': null,
                },
              },
            });
          }
          return _json({'status': 'sukses', 'data': const []});
        }),
      );

      final avatarBox = find.byKey(const Key('home-account-avatar'));
      expect(avatarBox, findsOneWidget);
      expect(
        find.descendant(of: avatarBox, matching: find.byType(ProductImage)),
        findsNothing,
      );
      expect(
        find.descendant(of: avatarBox, matching: find.text('S')),
        findsOneWidget,
      );
    });
  });
}

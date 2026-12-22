import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tokotani/models/photo_upload.dart';
import 'package:tokotani/providers/auth_provider.dart';
import 'package:tokotani/providers/order_provider.dart';
import 'package:tokotani/services/api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final photo = PhotoUpload(
    bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x01, 0x02, 0xFF, 0xD9]),
    filename: 'foto.jpg',
    mimeType: 'image/jpeg',
  );

  http.Response jsonResponse(Object body, {int statusCode = 200}) {
    return http.Response(
      jsonEncode(body),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  Map<String, dynamic> userJson({
    int id = 7,
    String name = 'Siti Tani',
    String? avatarUrl,
  }) {
    return {
      'id': id,
      'name': name,
      'email': 'siti@example.test',
      'avatar_url': avatarUrl,
    };
  }

  Map<String, dynamic> docJson(int id, {int orderId = 4}) {
    return {
      'id': id,
      'order_id': orderId,
      'user_id': 7,
      'original_filename': 'dok-$id.jpg',
      'mime_type': 'image/jpeg',
      'file_size': 2048 + id,
      'description': null,
      'file_url': 'http://localhost/api/pesanan/$orderId/dokumentasi/$id/file',
    };
  }

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    ApiService.authTokenReader = () async => 'token-uji';
    ApiService.onUnauthorized = null;
    ApiService.resetUnauthorizedGuard();
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
    ApiService.onUnauthorized = null;
  });

  group('AuthProvider avatar', () {
    test(
      'loads avatar and updates it while blocking concurrent actions',
      () async {
        final gate = Completer<void>();
        var avatarCalls = 0;
        String? currentAvatar = 'http://localhost/storage/lama.jpg';
        ApiService.httpClient = MockClient((request) async {
          if (request.method == 'GET' && request.url.path == '/api/auth/me') {
            return jsonResponse({
              'status': 'sukses',
              'data': {'user': userJson(avatarUrl: currentAvatar)},
            });
          }
          if (request.method == 'POST' &&
              request.url.path == '/api/profile/avatar') {
            avatarCalls++;
            await gate.future;
            currentAvatar = 'http://localhost/storage/baru.jpg';
            return jsonResponse({
              'status': 'sukses',
              'data': {'user': userJson(avatarUrl: currentAvatar)},
            });
          }
          fail('Unexpected request ${request.method} ${request.url.path}');
        });

        final auth = AuthProvider();
        await auth.initialize();
        expect(auth.avatarUrl, 'http://localhost/storage/lama.jpg');
        expect(auth.isAvatarBusy, isFalse);

        final pending = auth.updateAvatar(photo);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(avatarCalls, 1);
        expect(auth.isUpdatingAvatar, isTrue);
        expect(auth.isAvatarBusy, isTrue);

        expect(await auth.updateAvatar(photo), 'Foto profil masih diproses.');
        expect(avatarCalls, 1);

        gate.complete();
        expect(await pending, isNull);
        expect(auth.isUpdatingAvatar, isFalse);
        expect(auth.isAvatarBusy, isFalse);
        expect(auth.avatarUrl, 'http://localhost/storage/baru.jpg');
        auth.dispose();
      },
    );

    test('returns API validation errors and keeps old avatar', () async {
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: '/storage/lama.jpg')},
          });
        }
        return jsonResponse({
          'status': 'gagal',
          'code': 422,
          'message': 'Ukuran foto profil melebihi batas.',
        }, statusCode: 422);
      });

      final auth = AuthProvider();
      await auth.initialize();
      final error = await auth.updateAvatar(photo);

      expect(error, 'Ukuran foto profil melebihi batas.');
      expect(auth.avatarUrl, '/storage/lama.jpg');
      expect(auth.isUpdatingAvatar, isFalse);
      auth.dispose();
    });

    test('deletes avatar and blocks updates while deleting', () async {
      final gate = Completer<void>();
      var deleteCalls = 0;
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: '/storage/lama.jpg')},
          });
        }
        if (request.method == 'DELETE' &&
            request.url.path == '/api/profile/avatar') {
          deleteCalls++;
          await gate.future;
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: null)},
          });
        }
        fail('Unexpected request ${request.method} ${request.url.path}');
      });

      final auth = AuthProvider();
      await auth.initialize();

      final pending = auth.deleteAvatar();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(deleteCalls, 1);
      expect(auth.isDeletingAvatar, isTrue);
      expect(auth.isAvatarBusy, isTrue);
      expect(await auth.updateAvatar(photo), 'Foto profil masih diproses.');
      expect(await auth.deleteAvatar(), 'Foto profil masih diproses.');
      expect(deleteCalls, 1);

      gate.complete();
      expect(await pending, isNull);
      expect(auth.isDeletingAvatar, isFalse);
      expect(auth.avatarUrl, isNull);
      auth.dispose();
    });

    test('401 during avatar update clears session', () async {
      ApiService.httpClient = MockClient((request) async {
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return jsonResponse({
            'status': 'sukses',
            'data': {'user': userJson(avatarUrl: '/storage/lama.jpg')},
          });
        }
        return jsonResponse({
          'status': 'gagal',
          'code': 401,
          'message': 'Sesi berakhir.',
        }, statusCode: 401);
      });

      final auth = AuthProvider();
      await auth.initialize();
      final error = await auth.updateAvatar(photo);

      expect(error, 'Sesi berakhir.');
      expect(auth.isAuthenticated, isFalse);
      expect(auth.avatarUrl, isNull);
      expect(auth.errorMessage, 'Sesi Anda berakhir. Silakan masuk kembali.');
      expect(auth.isUpdatingAvatar, isFalse);
      auth.dispose();
    });
  });

  group('OrderProvider documentation', () {
    test(
      'loads documentations sorted by id and manages loading flag',
      () async {
        final gate = Completer<void>();
        var calls = 0;
        ApiService.httpClient = MockClient((request) async {
          calls++;
          await gate.future;
          return jsonResponse({
            'status': 'sukses',
            'data': [docJson(9), docJson(3), docJson(5)],
          });
        });

        final orders = OrderProvider();
        orders.bindUser(1);
        final pending = orders.loadDocumentations(4);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(calls, 1);
        expect(orders.isLoadingDocumentations(4), isTrue);
        expect(await orders.loadDocumentations(4), isNull);
        expect(calls, 1);

        gate.complete();
        expect(await pending, isNull);
        expect(orders.isLoadingDocumentations(4), isFalse);
        expect(orders.documentations(4).map((doc) => doc.id), [3, 5, 9]);
        expect(orders.documentationError(4), isNull);
        orders.dispose();
      },
    );

    test(
      'reports load errors and clears them after a successful retry',
      () async {
        var fail = true;
        ApiService.httpClient = MockClient((request) async {
          if (fail) {
            return jsonResponse({
              'status': 'gagal',
              'code': 500,
              'message': 'Gagal memuat dokumentasi.',
            }, statusCode: 500);
          }
          return jsonResponse({
            'status': 'sukses',
            'data': [docJson(1)],
          });
        });

        final orders = OrderProvider();
        orders.bindUser(1);

        expect(await orders.loadDocumentations(4), 'Gagal memuat dokumentasi.');
        expect(orders.documentationError(4), 'Gagal memuat dokumentasi.');
        expect(orders.isLoadingDocumentations(4), isFalse);
        expect(orders.documentations(4), isEmpty);

        fail = false;
        expect(await orders.loadDocumentations(4), isNull);
        expect(orders.documentationError(4), isNull);
        expect(orders.documentations(4).single.id, 1);
        orders.dispose();
      },
    );

    test(
      'uploads multiple photos, merges duplicates, and sorts by id',
      () async {
        var uploadMode = false;
        late String multipartBody;
        ApiService.httpClient = MockClient((request) async {
          if (!uploadMode) {
            return jsonResponse({
              'status': 'sukses',
              'data': [docJson(5), docJson(2)],
            });
          }
          multipartBody = latin1.decode(request.bodyBytes);
          return jsonResponse({
            'status': 'sukses',
            'data': {
              'documentations': [docJson(9), docJson(5), docJson(7)],
            },
          }, statusCode: 201);
        });

        final orders = OrderProvider();
        orders.bindUser(1);
        await orders.loadDocumentations(4);
        expect(orders.documentations(4).map((doc) => doc.id), [2, 5]);

        uploadMode = true;
        final error = await orders.uploadDocumentations(4, [photo, photo]);

        expect(error, isNull);
        expect(orders.isUploadingDocumentations(4), isFalse);
        expect(orders.documentations(4).map((doc) => doc.id), [2, 5, 7, 9]);
        expect(orders.documentationError(4), isNull);
        expect('photos[]'.allMatches(multipartBody), hasLength(2));
        orders.dispose();
      },
    );

    test(
      'blocks concurrent upload and rejects empty photos without HTTP',
      () async {
        final gate = Completer<void>();
        var calls = 0;
        ApiService.httpClient = MockClient((request) async {
          calls++;
          await gate.future;
          return jsonResponse({
            'status': 'sukses',
            'data': {'documentation': docJson(11)},
          }, statusCode: 201);
        });

        final orders = OrderProvider();
        orders.bindUser(1);

        expect(
          await orders.uploadDocumentations(4, const []),
          'Pilih minimal satu foto dokumentasi.',
        );
        expect(calls, 0);

        final pending = orders.uploadDocumentations(4, [photo]);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(calls, 1);
        expect(orders.isUploadingDocumentations(4), isTrue);
        expect(
          await orders.uploadDocumentations(4, [photo]),
          'Unggahan dokumentasi masih berlangsung.',
        );
        expect(calls, 1);

        gate.complete();
        expect(await pending, isNull);
        expect(orders.isUploadingDocumentations(4), isFalse);
        expect(orders.documentations(4).single.id, 11);
        orders.dispose();
      },
    );

    test(
      'returns upload errors and leaves existing documentations intact',
      () async {
        var uploadMode = false;
        ApiService.httpClient = MockClient((request) async {
          if (!uploadMode) {
            return jsonResponse({
              'status': 'sukses',
              'data': [docJson(3)],
            });
          }
          return jsonResponse({
            'status': 'gagal',
            'code': 422,
            'message': 'Maksimal 5 foto dokumentasi per pesanan.',
          }, statusCode: 422);
        });

        final orders = OrderProvider();
        orders.bindUser(1);
        await orders.loadDocumentations(4);

        uploadMode = true;
        final error = await orders.uploadDocumentations(4, [photo]);

        expect(error, 'Maksimal 5 foto dokumentasi per pesanan.');
        expect(orders.documentations(4).map((doc) => doc.id), [3]);
        expect(orders.isUploadingDocumentations(4), isFalse);
        orders.dispose();
      },
    );

    test('bindUser switches accounts and clears documentation state', () async {
      ApiService.httpClient = MockClient((request) async {
        return jsonResponse({
          'status': 'sukses',
          'data': [docJson(3)],
        });
      });

      final orders = OrderProvider();
      orders.bindUser(1);
      await orders.loadDocumentations(4);
      expect(orders.documentations(4), hasLength(1));

      orders.bindUser(2);
      expect(orders.documentations(4), isEmpty);
      expect(orders.documentationError(4), isNull);
      expect(orders.isLoadingDocumentations(4), isFalse);
      expect(orders.isUploadingDocumentations(4), isFalse);

      orders.bindUser(null);
      expect(orders.documentations(4), isEmpty);
      orders.dispose();
    });
  });
}

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tokotani/models/photo_upload.dart';
import 'package:tokotani/services/api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final jpeg = Uint8List.fromList([
    0xFF,
    0xD8,
    0xFF,
    0xE0,
    0x01,
    0x02,
    0xFF,
    0xD9,
  ]);

  http.Response jsonResponse(Object body, {int statusCode = 200}) {
    return http.Response(
      jsonEncode(body),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }

  PhotoUpload upload(String filename) =>
      PhotoUpload(bytes: jpeg, filename: filename, mimeType: 'image/jpeg');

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

  setUp(() {
    ApiService.authTokenReader = () async => 'token-rahasia';
    ApiService.onUnauthorized = null;
  });

  tearDown(() {
    ApiService.httpClient.close();
    ApiService.httpClient = http.Client();
    ApiService.authTokenReader = null;
    ApiService.onUnauthorized = null;
  });

  test(
    'updateAvatar sends multipart avatar with bearer and parses user',
    () async {
      late http.Request seen;
      late String body;
      ApiService.httpClient = MockClient((request) async {
        seen = request;
        body = latin1.decode(request.bodyBytes);
        return jsonResponse({
          'status': 'sukses',
          'data': {
            'user': {
              'id': 7,
              'name': 'Siti Tani',
              'avatar_url': 'http://localhost/storage/avatars/7/baru.jpg',
            },
          },
        });
      });

      final user = await ApiService.updateAvatar(upload('baru.jpg'));

      expect(seen.method, 'POST');
      expect(seen.url.path, '/api/profile/avatar');
      expect(header(seen, 'authorization'), 'Bearer token-rahasia');
      expect(header(seen, 'accept'), 'application/json');
      expect(
        header(seen, 'content-type'),
        startsWith('multipart/form-data; boundary='),
      );
      expect(countOccurrences(body, 'name="avatar"'), 1);
      expect(body, contains('filename="baru.jpg"'));
      expect(user['id'], 7);
      expect(user['avatar_url'], 'http://localhost/storage/avatars/7/baru.jpg');
    },
  );

  test(
    'updateAvatar parses a direct user payload and maps validation errors',
    () async {
      ApiService.httpClient = MockClient((request) async {
        return jsonResponse({
          'status': 'sukses',
          'data': {'id': 5, 'name': 'Budi', 'avatar_url': null},
        });
      });

      final user = await ApiService.updateAvatar(upload('foto.jpg'));
      expect(user['id'], 5);
      expect(user['avatar_url'], isNull);

      ApiService.httpClient = MockClient((request) async {
        return jsonResponse({
          'status': 'gagal',
          'code': 422,
          'message': 'Foto profil wajib berupa gambar.',
          'errors': {
            'avatar': ['Foto profil wajib berupa gambar.'],
          },
        }, statusCode: 422);
      });

      await expectLater(
        ApiService.updateAvatar(upload('salah.jpg')),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.errorType, 'errorType', ApiErrorType.validation)
              .having(
                (e) => e.message,
                'message',
                'Foto profil wajib berupa gambar.',
              ),
        ),
      );
    },
  );

  test('deleteAvatar calls DELETE and accepts direct user data', () async {
    late http.Request seen;
    ApiService.httpClient = MockClient((request) async {
      seen = request;
      return jsonResponse({
        'status': 'sukses',
        'data': {'id': 7, 'name': 'Siti Tani', 'avatar_url': null},
      });
    });

    final user = await ApiService.deleteAvatar();

    expect(seen.method, 'DELETE');
    expect(seen.url.path, '/api/profile/avatar');
    expect(header(seen, 'authorization'), 'Bearer token-rahasia');
    expect(user['avatar_url'], isNull);
  });

  test('getOrderDocumentations parses authenticated list', () async {
    late http.Request seen;
    ApiService.httpClient = MockClient((request) async {
      seen = request;
      return jsonResponse({
        'status': 'sukses',
        'data': [
          {
            'id': 12,
            'order_id': 4,
            'user_id': 7,
            'original_filename': 'panen.jpg',
            'mime_type': 'image/jpeg',
            'file_size': 2048,
            'description': 'Kondisi buah',
            'file_url': 'http://localhost/api/pesanan/4/dokumentasi/12/file',
          },
        ],
        'meta': {'total': 1},
      });
    });

    final docs = await ApiService.getOrderDocumentations(4);

    expect(seen.method, 'GET');
    expect(seen.url.path, '/api/pesanan/4/dokumentasi');
    expect(header(seen, 'authorization'), 'Bearer token-rahasia');
    expect(docs, hasLength(1));
    expect(docs.single.id, 12);
    expect(docs.single.orderId, 4);
    expect(docs.single.originalFilename, 'panen.jpg');
    expect(docs.single.fileSize, 2048);
  });

  test(
    'uploadOrderDocumentations sends repeated photos[] and description',
    () async {
      late http.Request seen;
      late String body;
      ApiService.httpClient = MockClient((request) async {
        seen = request;
        body = latin1.decode(request.bodyBytes);
        return jsonResponse({
          'status': 'sukses',
          'data': {
            'documentations': [
              {
                'id': 21,
                'order_id': 4,
                'original_filename': 'satu.jpg',
                'mime_type': 'image/jpeg',
                'file_size': jpeg.length,
              },
              {
                'id': 22,
                'order_id': 4,
                'original_filename': 'dua.jpg',
                'mime_type': 'image/jpeg',
                'file_size': jpeg.length,
              },
            ],
          },
        }, statusCode: 201);
      });

      final docs = await ApiService.uploadOrderDocumentations(4, [
        upload('satu.jpg'),
        upload('dua.jpg'),
      ], description: '  Bukti panen  ');

      expect(seen.method, 'POST');
      expect(seen.url.path, '/api/pesanan/4/dokumentasi');
      expect(header(seen, 'authorization'), 'Bearer token-rahasia');
      expect(
        header(seen, 'content-type'),
        startsWith('multipart/form-data; boundary='),
      );
      expect(countOccurrences(body, 'name="photos[]"'), 2);
      expect(countOccurrences(body, 'name="description"'), 1);
      expect(body, contains('Bukti panen'));
      expect(body, contains('filename="satu.jpg"'));
      expect(body, contains('filename="dua.jpg"'));
      expect(docs.map((doc) => doc.id), [21, 22]);
    },
  );

  test(
    'uploadOrderDocumentations accepts single documentation payload',
    () async {
      ApiService.httpClient = MockClient((request) async {
        return jsonResponse({
          'status': 'sukses',
          'data': {
            'documentation': {
              'id': 30,
              'order_id': 8,
              'original_filename': 'tunggal.jpg',
              'mime_type': 'image/jpeg',
              'file_size': 100,
            },
          },
        }, statusCode: 201);
      });

      final docs = await ApiService.uploadOrderDocumentations(8, [
        upload('tunggal.jpg'),
      ]);

      expect(docs.single.id, 30);
      expect(docs.single.originalFilename, 'tunggal.jpg');
    },
  );

  test(
    'uploadOrderDocumentations rejects empty selection before HTTP',
    () async {
      ApiService.httpClient = MockClient((request) async {
        fail('HTTP should not be called');
      });

      await expectLater(
        ApiService.uploadOrderDocumentations(8, const []),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.errorType, 'errorType', ApiErrorType.validation),
        ),
      );
    },
  );

  test('uploadOrderDocumentations propagates 403 order state errors', () async {
    ApiService.httpClient = MockClient((request) async {
      return jsonResponse({
        'status': 'gagal',
        'code': 403,
        'message':
            'Dokumentasi hanya dapat diunggah untuk pesanan yang sudah dibayar.',
      }, statusCode: 403);
    });

    await expectLater(
      ApiService.uploadOrderDocumentations(8, [upload('a.jpg')]),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 403)
            .having((e) => e.message, 'message', contains('sudah dibayar')),
      ),
    );
  });

  test('getOrderDocumentationFile downloads private bytes with auth', () async {
    late http.Request seen;
    ApiService.httpClient = MockClient((request) async {
      seen = request;
      return http.Response.bytes(
        jpeg,
        200,
        headers: {'content-type': 'image/jpeg'},
      );
    });

    final bytes = await ApiService.getOrderDocumentationFile(4, 21);

    expect(seen.method, 'GET');
    expect(seen.url.path, '/api/pesanan/4/dokumentasi/21/file');
    expect(header(seen, 'authorization'), 'Bearer token-rahasia');
    expect(header(seen, 'accept'), 'application/json');
    expect(bytes, jpeg);
  });

  test(
    'getOrderDocumentationFile rejects non-image and empty responses',
    () async {
      ApiService.httpClient = MockClient((request) async {
        return http.Response(
          '<html>login</html>',
          200,
          headers: {'content-type': 'text/html'},
        );
      });

      await expectLater(
        ApiService.getOrderDocumentationFile(4, 21),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 502),
        ),
      );

      ApiService.httpClient = MockClient((request) async {
        return http.Response.bytes(
          Uint8List(0),
          200,
          headers: {'content-type': 'image/jpeg'},
        );
      });

      await expectLater(
        ApiService.getOrderDocumentationFile(4, 21),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 502),
        ),
      );
    },
  );

  test('getOrderDocumentationFile handles HTTP JSON errors', () async {
    ApiService.httpClient = MockClient((request) async {
      return jsonResponse({
        'status': 'gagal',
        'code': 404,
        'message': 'File dokumentasi tidak ditemukan.',
      }, statusCode: 404);
    });

    await expectLater(
      ApiService.getOrderDocumentationFile(4, 999),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 404)
            .having(
              (e) => e.message,
              'message',
              'File dokumentasi tidak ditemukan.',
            ),
      ),
    );
  });

  test('401 on private documentation notifies unauthorized callback', () async {
    var called = 0;
    ApiService.onUnauthorized = () => called++;
    ApiService.httpClient = MockClient((request) async {
      return jsonResponse({
        'status': 'gagal',
        'code': 401,
        'message': 'Sesi berakhir.',
      }, statusCode: 401);
    });

    await expectLater(
      ApiService.getOrderDocumentationFile(4, 21),
      throwsA(
        isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
      ),
    );
    expect(called, 1);
  });
}

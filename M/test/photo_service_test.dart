import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:tokotani/core/utils/formatters.dart';
import 'package:tokotani/core/utils/order_status.dart';
import 'package:tokotani/models/order_documentation.dart';
import 'package:tokotani/models/photo_upload.dart';
import 'package:tokotani/services/photo_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final pngBytes = img.encodePng(img.Image(width: 2, height: 2));
  final jpegBytes = Uint8List.fromList([
    0xFF,
    0xD8,
    0xFF,
    0xE0,
    0x00,
    0x10,
    0x4A,
    0x46,
    0x49,
    0x46,
    0x00,
    0x01,
    0x01,
    0x00,
    0x00,
    0x01,
    0x00,
    0x01,
    0x00,
    0x00,
    0xFF,
    0xD9,
  ]);

  Uint8List ftypBox(String major, List<String> compatible) {
    final brands = [major, ...compatible];
    final size = 16 + compatible.length * 4;
    final bytes = BytesBuilder();
    bytes.add([
      (size >> 24) & 0xFF,
      (size >> 16) & 0xFF,
      (size >> 8) & 0xFF,
      size & 0xFF,
    ]);
    bytes.add(ascii.encode('ftyp'));
    bytes.add(ascii.encode(major));
    bytes.add(const [0, 0, 0, 0]);
    for (final brand in compatible) {
      bytes.add(ascii.encode(brand));
    }
    expect(brands.length, greaterThanOrEqualTo(1));
    return bytes.toBytes();
  }

  PhotoService serviceFor(
    List<XFile> files, {
    PhotoPicker? picker,
    PhotoHeicConverter? converter,
    PhotoValidator? validator,
  }) {
    return PhotoService(
      picker:
          picker ??
          (origin, limit) async {
            expect(limit, greaterThanOrEqualTo(1));
            return files;
          },
      heicConverter: converter,
      validator: validator ?? (_) async => true,
    );
  }

  test('detects JPEG, PNG, WebP, HEIC/HEIF, and rejects AVIF', () {
    expect(detectMimeType(jpegBytes), 'image/jpeg');
    expect(detectMimeType(pngBytes), 'image/png');
    final webp = Uint8List.fromList([
      ...ascii.encode('RIFF'),
      0,
      0,
      0,
      0,
      ...ascii.encode('WEBP'),
      0,
    ]);
    expect(detectMimeType(webp), 'image/webp');

    expect(isHeicOrHeif(ftypBox('heic', ['mif1', 'heic'])), isTrue);
    expect(isHeicOrHeif(ftypBox('mif1', ['heic'])), isTrue);
    expect(isHeicOrHeif(ftypBox('mif1', ['avif'])), isFalse);
    expect(detectMimeType(ftypBox('avif', ['mif1', 'avif'])), isNull);
    expect(detectMimeType(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });

  test('picks a valid image and normalizes extension and metadata', () async {
    var originSeen = PhotoOrigin.gallery;
    var limitSeen = 0;
    final service = PhotoService(
      picker: (origin, limit) async {
        originSeen = origin;
        limitSeen = limit;
        return [XFile.fromData(pngBytes, path: 'foto-panen.png')];
      },
      validator: (_) async => true,
    );

    final result = await service.pickAndPrepare(PhotoOrigin.gallery, limit: 1);

    expect(originSeen, PhotoOrigin.gallery);
    expect(limitSeen, 1);
    expect(result, hasLength(1));
    expect(result.single.mimeType, 'image/png');
    expect(result.single.filename, 'foto-panen.png');
    expect(result.single.bytes, pngBytes);
  });

  test('truncates excess files to the requested limit', () async {
    var limitSeen = 0;
    final service = PhotoService(
      picker: (origin, limit) async {
        expect(origin, PhotoOrigin.gallery);
        limitSeen = limit;
        return [
          XFile.fromData(jpegBytes, path: '1.jpg'),
          XFile.fromData(jpegBytes, path: '2.jpg'),
          XFile.fromData(jpegBytes, path: '3.jpg'),
        ];
      },
      validator: (_) async => true,
    );

    final result = await service.pickAndPrepare(PhotoOrigin.gallery, limit: 2);

    expect(limitSeen, 2);
    expect(result, hasLength(2));
    expect(result.map((e) => e.filename), ['1.jpg', '2.jpg']);
  });

  test('returns an empty list when the picker is cancelled', () async {
    final service = serviceFor(const []);
    expect(await service.pickAndPrepare(PhotoOrigin.camera), isEmpty);
  });

  test('converts HEIC through the injected native converter', () async {
    final heic = ftypBox('heic', ['mif1']);
    var converterCalls = 0;
    final service = PhotoService(
      picker: (_, _) async => [
        XFile.fromData(heic, path: r'C:\foto\liburan.heic'),
      ],
      heicConverter: (bytes) async {
        converterCalls++;
        expect(bytes, heic);
        return jpegBytes;
      },
      validator: (_) async => true,
    );

    final result = await service.pickAndPrepare(PhotoOrigin.gallery);

    expect(converterCalls, 1);
    expect(result.single.mimeType, 'image/jpeg');
    expect(result.single.filename, 'liburan.jpg');
    expect(result.single.bytes, jpegBytes);
  });

  test('rejects invalid HEIC conversion output', () async {
    final heic = ftypBox('heic', ['mif1']);
    final service = PhotoService(
      picker: (_, _) async => [XFile.fromData(heic, path: 'foto.heic')],
      heicConverter: (_) async => Uint8List.fromList([1, 2, 3]),
      validator: (_) async => true,
    );

    await expectLater(
      service.pickAndPrepare(PhotoOrigin.gallery),
      throwsA(
        isA<PhotoException>().having(
          (e) => e.kind,
          'kind',
          PhotoErrorKind.conversionFailed,
        ),
      ),
    );
  });

  test('maps native converter failures to conversionFailed', () async {
    final heic = ftypBox('heic', ['mif1']);
    final service = PhotoService(
      picker: (_, _) async => [XFile.fromData(heic, path: 'foto.heic')],
      heicConverter: (_) async => throw MissingPluginException(),
      validator: (_) async => true,
    );

    await expectLater(
      service.pickAndPrepare(PhotoOrigin.gallery),
      throwsA(
        isA<PhotoException>().having(
          (e) => e.kind,
          'kind',
          PhotoErrorKind.conversionFailed,
        ),
      ),
    );
  });

  test('rejects unsupported format, empty, and oversized files', () async {
    final unsupported = PhotoService(
      picker: (_, _) async => [
        XFile.fromData(Uint8List.fromList([1, 2, 3, 4]), path: 'foto.gif'),
      ],
      validator: (_) async => true,
    );
    await expectLater(
      unsupported.pickAndPrepare(PhotoOrigin.gallery),
      throwsA(
        isA<PhotoException>().having(
          (e) => e.kind,
          'kind',
          PhotoErrorKind.unsupportedType,
        ),
      ),
    );

    final empty = PhotoService(
      picker: (_, _) async => [XFile.fromData(Uint8List(0), path: 'empty.jpg')],
      validator: (_) async => true,
    );
    await expectLater(
      empty.pickAndPrepare(PhotoOrigin.gallery),
      throwsA(
        isA<PhotoException>().having(
          (e) => e.kind,
          'kind',
          PhotoErrorKind.invalidImage,
        ),
      ),
    );

    final huge = Uint8List(PhotoService.maxBytes + 1);
    huge.setRange(0, 3, [0xFF, 0xD8, 0xFF]);
    final oversized = serviceFor([XFile.fromData(huge, path: 'besar.jpg')]);
    await expectLater(
      oversized.pickAndPrepare(PhotoOrigin.gallery),
      throwsA(
        isA<PhotoException>().having(
          (e) => e.kind,
          'kind',
          PhotoErrorKind.tooLarge,
        ),
      ),
    );
  });

  test('accepts a file exactly at the five megabyte boundary', () async {
    final limitBytes = Uint8List(PhotoService.maxBytes);
    limitBytes.setRange(0, 3, [0xFF, 0xD8, 0xFF]);
    final service = serviceFor([XFile.fromData(limitBytes, path: 'pas.jpg')]);

    final result = await service.pickAndPrepare(PhotoOrigin.gallery);
    expect(result.single.sizeBytes, PhotoService.maxBytes);
  });

  test('validates real image bytes with image package by default', () async {
    final valid = PhotoService(
      picker: (_, _) async => [XFile.fromData(pngBytes, path: 'asli.png')],
    );
    final result = await valid.pickAndPrepare(PhotoOrigin.gallery);
    expect(result.single.mimeType, 'image/png');

    final corrupt = PhotoService(
      picker: (_, _) async => [
        XFile.fromData(
          Uint8List.fromList([0xFF, 0xD8, 0xFF, 0x00, 0x01, 0x02]),
          path: 'rusak.jpg',
        ),
      ],
    );
    await expectLater(
      corrupt.pickAndPrepare(PhotoOrigin.gallery),
      throwsA(
        isA<PhotoException>().having(
          (e) => e.kind,
          'kind',
          PhotoErrorKind.invalidImage,
        ),
      ),
    );
  });

  test(
    'maps permission, permanent denial, busy, and missing plugin errors',
    () async {
      Future<PhotoException> errorFor(
        Object error, {
        PhotoOrigin origin = PhotoOrigin.camera,
      }) async {
        final service = PhotoService(
          picker: (_, _) async => throw error,
          validator: (_) async => true,
        );
        try {
          await service.pickAndPrepare(origin);
          fail('Expected PhotoException');
        } on PhotoException catch (e) {
          return e;
        }
      }

      expect(
        (await errorFor(PlatformException(code: 'camera_access_denied'))).kind,
        PhotoErrorKind.cameraDenied,
      );
      expect(
        (await errorFor(
          PlatformException(code: 'photo_access_denied'),
          origin: PhotoOrigin.gallery,
        )).kind,
        PhotoErrorKind.galleryDenied,
      );
      final permanent = await errorFor(
        PlatformException(code: 'camera_access_denied_without_prompt'),
      );
      expect(permanent.kind, PhotoErrorKind.permanentlyDenied);
      expect(permanent.canOpenSettings, isTrue);
      expect(permanent.message, contains('Pengaturan'));
      expect(
        (await errorFor(PlatformException(code: 'already_active'))).kind,
        PhotoErrorKind.pickerBusy,
      );
      expect(
        (await errorFor(PlatformException(code: 'no_available_camera'))).kind,
        PhotoErrorKind.cameraUnavailable,
      );
      expect(
        (await errorFor(
          MissingPluginException(),
          origin: PhotoOrigin.gallery,
        )).kind,
        PhotoErrorKind.cameraUnavailable,
      );
    },
  );

  test('formats file sizes and order documentation', () {
    expect(formatFileSize(512), '512 B');
    expect(formatFileSize(1536), '2 KB');
    expect(formatFileSize(5 * 1024 * 1024), '5,0 MB');

    final doc = OrderDocumentation.fromJson({
      'id': 9,
      'order_id': 7,
      'user_id': 3,
      'original_filename': 'bukti.jpg',
      'mime_type': 'image/jpeg',
      'file_size': 2048,
      'description': 'Bukti panen',
      'file_url': 'http://localhost/api/pesanan/7/dokumentasi/9/file',
      'created_at': '2026-12-21T10:00:00+07:00',
    });
    expect(doc.id, 9);
    expect(doc.orderId, 7);
    expect(doc.userId, 3);
    expect(doc.originalFilename, 'bukti.jpg');
    expect(doc.fileSize, 2048);
    expect(doc.description, 'Bukti panen');
    expect(OrderDocumentation.maxPerOrder, 5);
  });

  test('order status allows documentation only after payment', () {
    for (final status in [
      'dibayar',
      'diproses',
      'dikirim',
      'tiba',
      'selesai',
    ]) {
      expect(
        OrderStatus.canUploadDocumentation(status),
        isTrue,
        reason: status,
      );
    }
    for (final status in [
      'menunggu_pembayaran',
      'menunggu_konfirmasi',
      'pending_cancellation',
      'dibatalkan',
    ]) {
      expect(
        OrderStatus.canUploadDocumentation(status),
        isFalse,
        reason: status,
      );
    }
  });
}

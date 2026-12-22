import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../models/photo_upload.dart';

/// Jenis kegagalan pemilihan atau pemrosesan foto.
enum PhotoErrorKind {
  cameraDenied,
  galleryDenied,
  permanentlyDenied,
  cameraUnavailable,
  pickerBusy,
  unsupportedType,
  tooLarge,
  invalidImage,
  readFailed,
  conversionFailed,
  limitExceeded,
  unknown,
}

/// Galat foto dengan pesan yang siap ditampilkan kepada pengguna.
class PhotoException implements Exception {
  const PhotoException(this.kind, this.message);

  final PhotoErrorKind kind;
  final String message;

  bool get canOpenSettings => kind == PhotoErrorKind.permanentlyDenied;

  @override
  String toString() => message;
}

/// Kontrak pemilihan foto agar halaman dan pengujian tidak bergantung plugin.
abstract class PhotoSelector {
  Future<List<PhotoUpload>> pickAndPrepare(PhotoOrigin origin, {int limit = 1});
}

typedef PhotoPicker =
    Future<List<XFile>> Function(PhotoOrigin origin, int limit);
typedef PhotoHeicConverter = Future<Uint8List> Function(Uint8List bytes);
typedef PhotoValidator = Future<bool> Function(Uint8List bytes);

class PhotoService implements PhotoSelector {
  PhotoService({
    PhotoPicker? picker,
    PhotoHeicConverter? heicConverter,
    PhotoValidator? validator,
  }) : _picker = picker ?? _pickWithImagePicker,
       _heicConverter = heicConverter ?? _convertHeicWithPlugin,
       _validator = validator ?? _validateWithImagePackage;

  static const int maxBytes = 5 * 1024 * 1024;
  static const int maxDimension = 1600;
  static const int pickerQuality = 85;

  static const Set<String> _heicBrands = {
    'heic',
    'heix',
    'hevc',
    'hevx',
    'heim',
    'heis',
    'hevm',
    'hevs',
    'heif',
  };
  static const Set<String> _genericHeifBrands = {'mif1', 'msf1'};

  final PhotoPicker _picker;
  final PhotoHeicConverter _heicConverter;
  final PhotoValidator _validator;

  @override
  Future<List<PhotoUpload>> pickAndPrepare(
    PhotoOrigin origin, {
    int limit = 1,
  }) async {
    if (limit < 1) {
      throw const PhotoException(
        PhotoErrorKind.limitExceeded,
        'Batas jumlah foto tidak valid.',
      );
    }

    final List<XFile> files;
    try {
      files = await _picker(origin, limit);
    } on PhotoException {
      rethrow;
    } on PlatformException catch (error) {
      throw _mapPlatformError(error, origin);
    } on MissingPluginException {
      throw PhotoException(
        PhotoErrorKind.cameraUnavailable,
        origin == PhotoOrigin.camera
            ? 'Kamera tidak tersedia di perangkat ini.'
            : 'Galeri foto tidak tersedia di perangkat ini.',
      );
    } catch (_) {
      throw const PhotoException(
        PhotoErrorKind.unknown,
        'Foto belum dapat dipilih. Silakan coba lagi.',
      );
    }

    if (files.isEmpty) return const [];
    final limited = files.take(limit).toList(growable: false);
    final result = <PhotoUpload>[];
    for (final file in limited) {
      result.add(await _prepareFile(file));
    }
    return result;
  }

  Future<PhotoUpload> _prepareFile(XFile file) async {
    final Uint8List original;
    try {
      original = await file.readAsBytes();
    } catch (_) {
      throw const PhotoException(
        PhotoErrorKind.readFailed,
        'Foto tidak dapat dibaca. Coba pilih foto lain.',
      );
    }
    if (original.isEmpty) {
      throw const PhotoException(
        PhotoErrorKind.invalidImage,
        'Foto kosong atau rusak. Coba pilih foto lain.',
      );
    }

    final originalMime = detectMimeType(original);
    if (originalMime == null) {
      throw const PhotoException(
        PhotoErrorKind.unsupportedType,
        'Format foto tidak didukung. Gunakan JPG, PNG, atau WebP.',
      );
    }

    var bytes = original;
    var mimeType = originalMime;
    var filename = file.name.trim();

    if (isHeicOrHeif(original)) {
      try {
        bytes = await _heicConverter(original);
      } on PhotoException {
        rethrow;
      } catch (_) {
        throw const PhotoException(
          PhotoErrorKind.conversionFailed,
          'Foto HEIC/HEIF belum dapat dikonversi ke JPG. Pilih format JPG, PNG, atau WebP.',
        );
      }
      if (bytes.isEmpty || detectMimeType(bytes) != 'image/jpeg') {
        throw const PhotoException(
          PhotoErrorKind.conversionFailed,
          'Foto HEIC/HEIF belum dapat dikonversi ke JPG. Pilih format JPG, PNG, atau WebP.',
        );
      }
      mimeType = 'image/jpeg';
      final base = _baseName(filename);
      filename = '${base.isEmpty ? 'foto' : base}.jpg';
    }

    if (bytes.length > maxBytes) {
      throw const PhotoException(
        PhotoErrorKind.tooLarge,
        'Ukuran foto melebihi batas 5 MB. Pilih foto yang lebih kecil.',
      );
    }

    bool valid;
    try {
      valid = await _validator(bytes);
    } catch (_) {
      valid = false;
    }
    if (!valid) {
      throw const PhotoException(
        PhotoErrorKind.invalidImage,
        'Foto rusak atau tidak dapat diproses. Coba pilih foto lain.',
      );
    }

    if (filename.isEmpty) filename = 'foto';
    return PhotoUpload(
      bytes: bytes,
      filename: _normalizeFilename(filename, mimeType),
      mimeType: mimeType,
    );
  }

  static PhotoException _mapPlatformError(
    PlatformException error,
    PhotoOrigin origin,
  ) {
    final raw = '${error.code} ${error.message ?? ''}'.toLowerCase();
    final code = error.code.toLowerCase();
    final fromCamera = origin == PhotoOrigin.camera;

    if (code.contains('already_active')) {
      return const PhotoException(
        PhotoErrorKind.pickerBusy,
        'Pemilih foto masih terbuka. Selesaikan atau tutup terlebih dahulu.',
      );
    }
    if (code.contains('no_available_camera') ||
        code.contains('camera_unavailable')) {
      return const PhotoException(
        PhotoErrorKind.cameraUnavailable,
        'Kamera tidak tersedia di perangkat ini.',
      );
    }
    if (code.contains('without_prompt') ||
        code.contains('restricted') ||
        code.contains('permanently_denied')) {
      return PhotoException(
        PhotoErrorKind.permanentlyDenied,
        fromCamera
            ? 'Izin kamera dinonaktifkan. Buka Pengaturan perangkat untuk mengaktifkan izin kamera TaniMart.'
            : 'Izin galeri foto dinonaktifkan. Buka Pengaturan perangkat untuk mengaktifkan izin foto TaniMart.',
      );
    }
    if (code.contains('camera_access_denied') ||
        raw.contains('camera_access_denied')) {
      return const PhotoException(
        PhotoErrorKind.cameraDenied,
        'Izin kamera diperlukan untuk mengambil foto. Izinkan akses kamera saat diminta.',
      );
    }
    if (code.contains('photo_access_denied') ||
        raw.contains('photo_access_denied')) {
      return const PhotoException(
        PhotoErrorKind.galleryDenied,
        'Izin galeri diperlukan untuk memilih foto. Izinkan akses foto saat diminta.',
      );
    }
    if (code.contains('camera') && raw.contains('denied')) {
      return const PhotoException(
        PhotoErrorKind.cameraDenied,
        'Izin kamera diperlukan untuk mengambil foto. Izinkan akses kamera saat diminta.',
      );
    }
    if ((code.contains('photo') || code.contains('gallery')) &&
        raw.contains('denied')) {
      return const PhotoException(
        PhotoErrorKind.galleryDenied,
        'Izin galeri diperlukan untuk memilih foto. Izinkan akses foto saat diminta.',
      );
    }
    return const PhotoException(
      PhotoErrorKind.unknown,
      'Foto belum dapat dipilih. Silakan coba lagi.',
    );
  }

  static Future<List<XFile>> _pickWithImagePicker(
    PhotoOrigin origin,
    int limit,
  ) async {
    final picker = ImagePicker();
    if (origin == PhotoOrigin.camera) {
      final file = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: maxDimension.toDouble(),
        maxHeight: maxDimension.toDouble(),
        imageQuality: pickerQuality,
        preferredCameraDevice: CameraDevice.rear,
        requestFullMetadata: false,
      );
      return <XFile>[?file];
    }
    if (limit == 1) {
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: maxDimension.toDouble(),
        maxHeight: maxDimension.toDouble(),
        imageQuality: pickerQuality,
        requestFullMetadata: false,
      );
      return <XFile>[?file];
    }
    return picker.pickMultiImage(
      maxWidth: maxDimension.toDouble(),
      maxHeight: maxDimension.toDouble(),
      imageQuality: pickerQuality,
      limit: limit,
      requestFullMetadata: false,
    );
  }

  static Future<Uint8List> _convertHeicWithPlugin(Uint8List bytes) {
    return FlutterImageCompress.compressWithList(
      bytes,
      minWidth: maxDimension,
      minHeight: maxDimension,
      quality: pickerQuality,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true,
      keepExif: false,
    );
  }

  static Future<bool> _validateWithImagePackage(Uint8List bytes) {
    return compute(_canDecodeImage, bytes);
  }

  static String _baseName(String filename) {
    final normalized = filename.replaceAll('\\', '/');
    final file = normalized.split('/').last;
    final dot = file.lastIndexOf('.');
    return dot > 0 ? file.substring(0, dot) : file;
  }

  static String _normalizeFilename(String filename, String mimeType) {
    final safe = filename.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    final ext = switch (mimeType) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
    final lower = safe.toLowerCase();
    if (lower.endsWith('.$ext') || (ext == 'jpg' && lower.endsWith('.jpeg'))) {
      return safe;
    }
    final base = _baseName(safe);
    return '${base.isEmpty ? 'foto' : base}.$ext';
  }
}

bool _canDecodeImage(Uint8List bytes) => img.decodeImage(bytes) != null;

/// Mendeteksi format gambar yang diizinkan backend dan HEIC/HEIF.
String? detectMimeType(Uint8List bytes) {
  if (_startsWith(bytes, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (_startsWith(bytes, const [
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ])) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      _matchesAscii(bytes, 0, 'RIFF') &&
      _matchesAscii(bytes, 8, 'WEBP')) {
    return 'image/webp';
  }
  if (isHeicOrHeif(bytes)) return 'image/heic';
  return null;
}

/// Mendeteksi kontainer HEIC/HEIF, bukan AVIF.
bool isHeicOrHeif(Uint8List bytes) {
  if (bytes.length < 16 || !_matchesAscii(bytes, 4, 'ftyp')) return false;
  final boxSize =
      (bytes[0] << 24) | (bytes[1] << 16) | (bytes[2] << 8) | bytes[3];
  final end = boxSize >= 16 && boxSize <= bytes.length ? boxSize : bytes.length;
  final major = _brandAt(bytes, 8, end);
  if (major == null) return false;
  if (PhotoService._heicBrands.contains(major)) return true;
  var genericHeif = PhotoService._genericHeifBrands.contains(major);
  var isAvif = major == 'avif' || major == 'avis';
  for (var offset = 16; offset + 4 <= end; offset += 4) {
    final brand = _brandAt(bytes, offset, end);
    if (brand == null) break;
    if (PhotoService._heicBrands.contains(brand)) return true;
    if (PhotoService._genericHeifBrands.contains(brand)) genericHeif = true;
    if (brand == 'avif' || brand == 'avis') isAvif = true;
  }
  return genericHeif && !isAvif;
}

String? _brandAt(Uint8List bytes, int offset, int end) {
  if (offset < 0 || offset + 4 > end) return null;
  return String.fromCharCodes(bytes.sublist(offset, offset + 4)).toLowerCase();
}

bool _startsWith(Uint8List bytes, List<int> signature) {
  if (bytes.length < signature.length) return false;
  for (var i = 0; i < signature.length; i++) {
    if (bytes[i] != signature[i]) return false;
  }
  return true;
}

bool _matchesAscii(Uint8List bytes, int offset, String text) {
  if (offset < 0 || offset + text.length > bytes.length) return false;
  for (var i = 0; i < text.length; i++) {
    if (bytes[offset + i] != text.codeUnitAt(i)) return false;
  }
  return true;
}

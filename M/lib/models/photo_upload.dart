import 'dart:typed_data';

/// Asal foto yang dipilih pelanggan.
enum PhotoOrigin { camera, gallery }

/// Foto yang sudah divalidasi dan siap dikirim ke API.
class PhotoUpload {
  const PhotoUpload({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;

  int get sizeBytes => bytes.length;
}

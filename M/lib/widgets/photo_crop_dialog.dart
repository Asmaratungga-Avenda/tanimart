import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../models/photo_upload.dart';

/// Ukuran sisi hasil crop foto profil (piksel).
const int avatarCropOutputSize = 512;

/// Memotong foto sumber menjadi persegi 1:1 sesuai skala dan geseran viewport.
///
/// [viewportSize] adalah sisi area pratinjau persegi dalam piksel logis.
/// [offset] adalah geseran konten (piksel logis) dari posisi tengah.
/// Fungsi ini murni (tanpa widget) agar mudah diuji.
Uint8List cropAvatarToSquare({
  required Uint8List bytes,
  double scale = 1,
  Offset offset = Offset.zero,
  double viewportSize = 280,
  int outputSize = avatarCropOutputSize,
}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('Foto tidak dapat dibaca.');
  }
  final source = img.bakeOrientation(decoded);
  final w = source.width;
  final h = source.height;
  final shortSide = w < h ? w : h;
  if (shortSide <= 0 || viewportSize <= 0) {
    throw const FormatException('Ukuran foto tidak valid.');
  }

  final zoom = scale.clamp(1.0, 4.0);
  // BoxFit.cover pada viewport persegi: sisi terpendek mengisi viewport.
  final coverScale = viewportSize / shortSide;
  final sourcePerViewport = 1 / (coverScale * zoom);
  final cropSide = (viewportSize * sourcePerViewport).round().clamp(
    1,
    shortSide,
  );

  final centerX = w / 2;
  final centerY = h / 2;
  final rawLeft = centerX + (-viewportSize / 2 - offset.dx) * sourcePerViewport;
  final rawTop = centerY + (-viewportSize / 2 - offset.dy) * sourcePerViewport;

  final maxLeft = (w - cropSide).clamp(0, w);
  final maxTop = (h - cropSide).clamp(0, h);
  final left = rawLeft.round().clamp(0, maxLeft);
  final top = rawTop.round().clamp(0, maxTop);

  var cropped = img.copyCrop(
    source,
    x: left,
    y: top,
    width: cropSide,
    height: cropSide,
  );
  if (cropped.width != outputSize || cropped.height != outputSize) {
    cropped = img.copyResize(
      cropped,
      width: outputSize,
      height: outputSize,
      interpolation: img.Interpolation.average,
    );
  }
  return Uint8List.fromList(img.encodeJpg(cropped, quality: 88));
}

/// Dialog crop 1:1 dengan geser, cubit/zoom, pratinjau bulat, lalu simpan.
///
/// Mengembalikan [PhotoUpload] hasil crop (JPEG persegi) atau `null` bila
/// dibatalkan.
Future<PhotoUpload?> showAvatarCropDialog(
  BuildContext context, {
  required PhotoUpload photo,
}) {
  return showDialog<PhotoUpload>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AvatarCropDialog(photo: photo),
  );
}

class _AvatarCropDialog extends StatefulWidget {
  const _AvatarCropDialog({required this.photo});

  final PhotoUpload photo;

  @override
  State<_AvatarCropDialog> createState() => _AvatarCropDialogState();
}

class _AvatarCropDialogState extends State<_AvatarCropDialog> {
  static const double _maxScale = 4;

  double _scale = 1;
  Offset _offset = Offset.zero;
  double _viewport = 280;

  double _startScale = 1;
  Offset _startOffset = Offset.zero;
  Offset _startFocal = Offset.zero;
  bool _processing = false;

  Offset _clampOffset(Offset value, double scale) {
    final maxPan = _viewport * (scale - 1) / 2;
    return Offset(
      value.dx.clamp(-maxPan, maxPan),
      value.dy.clamp(-maxPan, maxPan),
    );
  }

  void _onScaleStart(ScaleStartDetails details) {
    _startScale = _scale;
    _startOffset = _offset;
    _startFocal = details.localFocalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final nextScale = (_startScale * details.scale).clamp(1.0, _maxScale);
    final nextOffset = _startOffset + (details.localFocalPoint - _startFocal);
    setState(() {
      _scale = nextScale;
      _offset = _clampOffset(nextOffset, nextScale);
    });
  }

  void _setScale(double value) {
    final nextScale = value.clamp(1.0, _maxScale);
    setState(() {
      _scale = nextScale;
      _offset = _clampOffset(_offset, nextScale);
    });
  }

  Future<void> _confirm() async {
    if (_processing) return;
    setState(() => _processing = true);
    try {
      final bytes = cropAvatarToSquare(
        bytes: widget.photo.bytes,
        scale: _scale,
        offset: _offset,
        viewportSize: _viewport,
      );
      if (!mounted) return;
      Navigator.of(context).pop(
        PhotoUpload(
          bytes: bytes,
          filename: 'avatar.jpg',
          mimeType: 'image/jpeg',
        ),
      );
    } on Object {
      if (!mounted) return;
      setState(() => _processing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto tidak dapat diproses. Pilih foto lain.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Dialog(
      backgroundColor: p.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pratinjau Foto Profil',
                      style: text.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup pratinjau',
                    visualDensity: VisualDensity.compact,
                    onPressed: _processing
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Geser dan cubit untuk mengatur posisi. Area persegi akan dipotong 1:1.',
                style: text.bodySmall?.copyWith(color: p.textSecondary),
              ),
              const SizedBox(height: AppSpacing.md),
              LayoutBuilder(
                builder: (context, constraints) {
                  final side = (constraints.maxWidth < 280.0
                          ? constraints.maxWidth
                          : 280.0)
                      .clamp(120.0, 280.0)
                      .toDouble();
                  _viewport = side;
                  return Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: SizedBox(
                        width: side,
                        height: side,
                        child: GestureDetector(
                          key: const Key('avatar-crop-viewport'),
                          behavior: HitTestBehavior.opaque,
                          onScaleStart: _onScaleStart,
                          onScaleUpdate: _onScaleUpdate,
                          child: ColoredBox(
                            color: p.sunken,
                            child: ClipRect(
                              child: Transform.translate(
                                offset: _offset,
                                child: Transform.scale(
                                  scale: _scale,
                                  child: Image.memory(
                                    widget.photo.bytes,
                                    width: side,
                                    height: side,
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                    errorBuilder: (context, _, _) => Center(
                                      child: Icon(
                                        Icons.broken_image_outlined,
                                        size: 36,
                                        color: p.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  _RoundPreview(
                    bytes: widget.photo.bytes,
                    size: 56,
                    scale: _scale,
                    offset: _offset,
                    viewport: _viewport,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Perbesar',
                          style: text.labelSmall?.copyWith(
                            color: p.textSecondary,
                          ),
                        ),
                        Slider(
                          key: const Key('avatar-crop-zoom'),
                          value: _scale,
                          min: 1,
                          max: _maxScale,
                          onChanged: _processing ? null : _setScale,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Icon(
                    Icons.image_outlined,
                    size: AppIconSize.sm,
                    color: p.textMuted,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.photo.filename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '1:1 · ${avatarCropOutputSize}px',
                    style: text.labelSmall?.copyWith(color: p.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _processing
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: FilledButton(
                      key: const Key('photo-preview-confirm'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: _processing ? null : _confirm,
                      child: _processing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Simpan Foto',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundPreview extends StatelessWidget {
  const _RoundPreview({
    required this.bytes,
    required this.size,
    required this.scale,
    required this.offset,
    required this.viewport,
  });

  final Uint8List bytes;
  final double size;
  final double scale;
  final Offset offset;
  final double viewport;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ratio = viewport <= 0 ? 0.0 : size / viewport;
    final cacheWidth = (size * MediaQuery.devicePixelRatioOf(context) * 2)
        .round();
    return Container(
      key: const Key('avatar-crop-preview'),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.sunken,
        shape: BoxShape.circle,
        border: Border.all(color: p.border),
      ),
      child: ClipOval(
        child: Transform.translate(
          offset: offset * ratio,
          child: Transform.scale(
            scale: scale,
            child: Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              cacheWidth: cacheWidth,
              gaplessPlayback: true,
              errorBuilder: (context, _, _) => const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/formatters.dart';
import '../models/photo_upload.dart';
import '../services/photo_service.dart';

/// Lembar pilihan sumber foto: kamera atau galeri.
Future<PhotoOrigin?> showPhotoSourceSheet(
  BuildContext context, {
  String title = 'Pilih Sumber Foto',
}) {
  return showModalBottomSheet<PhotoOrigin>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    builder: (sheetContext) {
      final text = Theme.of(sheetContext).textTheme;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            0,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: text.titleMedium),
              const SizedBox(height: AppSpacing.md),
              _SourceTile(
                key: const Key('photo-source-camera'),
                icon: Icons.photo_camera_outlined,
                title: 'Kamera',
                subtitle: 'Ambil foto baru',
                onTap: () => Navigator.of(sheetContext).pop(PhotoOrigin.camera),
              ),
              const SizedBox(height: AppSpacing.sm),
              _SourceTile(
                key: const Key('photo-source-gallery'),
                icon: Icons.photo_library_outlined,
                title: 'Galeri',
                subtitle: 'Pilih foto yang sudah tersimpan',
                onTap: () =>
                    Navigator.of(sheetContext).pop(PhotoOrigin.gallery),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Material(
      color: p.sunken,
      borderRadius: BorderRadius.circular(AppRadius.md),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, color: p.brandText, size: AppIconSize.lg),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dialog pratinjau satu atau beberapa foto sebelum diunggah.
Future<bool> showPhotoPreviewDialog(
  BuildContext context, {
  required List<PhotoUpload> photos,
  String title = 'Pratinjau Foto',
  String confirmLabel = 'Unggah Foto',
}) async {
  if (photos.isEmpty) return false;
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _PhotoPreviewDialog(
      photos: photos,
      title: title,
      confirmLabel: confirmLabel,
    ),
  );
  return result ?? false;
}

class _PhotoPreviewDialog extends StatefulWidget {
  const _PhotoPreviewDialog({
    required this.photos,
    required this.title,
    required this.confirmLabel,
  });

  final List<PhotoUpload> photos;
  final String title;
  final String confirmLabel;

  @override
  State<_PhotoPreviewDialog> createState() => _PhotoPreviewDialogState();
}

class _PhotoPreviewDialogState extends State<_PhotoPreviewDialog> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final photo = widget.photos[_index];
    final mimeLabel = switch (photo.mimeType) {
      'image/png' => 'PNG',
      'image/webp' => 'WebP',
      _ => 'JPG',
    };
    return Dialog(
      backgroundColor: p.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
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
                  Expanded(child: Text(widget.title, style: text.titleMedium)),
                  if (widget.photos.length > 1)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        '${_index + 1}/${widget.photos.length}',
                        style: text.labelMedium?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Tutup pratinjau',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(false),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              SizedBox(
                height: 248,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: ColoredBox(
                    color: p.sunken,
                    child: PageView.builder(
                      controller: _controller,
                      itemCount: widget.photos.length,
                      onPageChanged: (index) => setState(() => _index = index),
                      itemBuilder: (_, i) =>
                          _PreviewImage(photo: widget.photos[i]),
                    ),
                  ),
                ),
              ),
              if (widget.photos.length > 1) ...[
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < widget.photos.length; i++)
                      AnimatedContainer(
                        duration: AppDurations.fast,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _index ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _index ? p.brand : p.border,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.sm),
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
                      photo.filename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${formatFileSize(photo.sizeBytes)} · $mimeLabel',
                    style: text.labelSmall?.copyWith(color: p.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(false),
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
                      onPressed: () => Navigator.of(context).pop(true),
                      child: Text(
                        widget.confirmLabel,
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

class _PreviewImage extends StatelessWidget {
  const _PreviewImage({required this.photo});

  final PhotoUpload photo;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Image.memory(
      photo.bytes,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      errorBuilder: (context, _, _) => Center(
        child: Icon(Icons.broken_image_outlined, size: 36, color: p.textMuted),
      ),
    );
  }
}

/// Menampilkan pesan galat foto dengan panduan yang sesuai jenis galat.
Future<void> showPhotoException(
  BuildContext context,
  PhotoException error,
) async {
  final title = switch (error.kind) {
    PhotoErrorKind.cameraDenied ||
    PhotoErrorKind.galleryDenied => 'Izin Diperlukan',
    PhotoErrorKind.permanentlyDenied => 'Izin Dinonaktifkan',
    PhotoErrorKind.cameraUnavailable => 'Kamera Tidak Tersedia',
    PhotoErrorKind.pickerBusy => 'Pemilih Foto Sedang Aktif',
    PhotoErrorKind.unsupportedType => 'Format Tidak Didukung',
    PhotoErrorKind.tooLarge => 'Ukuran Terlalu Besar',
    PhotoErrorKind.invalidImage ||
    PhotoErrorKind.readFailed ||
    PhotoErrorKind.conversionFailed => 'Foto Tidak Dapat Diproses',
    PhotoErrorKind.unknown ||
    PhotoErrorKind.limitExceeded => 'Foto Gagal Dipilih',
  };
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.photo_camera_back_outlined),
      title: Text(title),
      content: Text(error.message),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Mengerti'),
        ),
      ],
    ),
  );
}

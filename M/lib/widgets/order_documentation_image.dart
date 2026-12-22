import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/formatters.dart';
import '../models/order_documentation.dart';
import '../services/api_service.dart';

typedef DocumentationFileLoader =
    Future<Uint8List> Function(int orderId, int documentationId);

/// Foto dokumentasi privat yang dimuat lewat API terautentikasi.
///
/// Sengaja tidak memakai `Image.network`/URL publik karena berkas berada di
/// disk privat Laravel dan hanya bisa dibaca pemilik pesanan/admin.
class OrderDocumentationImage extends StatefulWidget {
  const OrderDocumentationImage({
    super.key,
    required this.orderId,
    required this.documentationId,
    this.fit = BoxFit.cover,
    this.loader,
  });

  final int orderId;
  final int documentationId;
  final BoxFit fit;
  final DocumentationFileLoader? loader;

  @override
  State<OrderDocumentationImage> createState() =>
      _OrderDocumentationImageState();
}

class _OrderDocumentationImageState extends State<OrderDocumentationImage> {
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant OrderDocumentationImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId ||
        oldWidget.documentationId != widget.documentationId ||
        oldWidget.loader != widget.loader) {
      _future = _load();
    }
  }

  Future<Uint8List> _load() {
    final loader = widget.loader;
    if (loader != null) return loader(widget.orderId, widget.documentationId);
    return ApiService.getOrderDocumentationFile(
      widget.orderId,
      widget.documentationId,
    );
  }

  void _retry() {
    setState(() {
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return _LoadingBox(
            key: ValueKey('doc-loading-${widget.documentationId}'),
          );
        }
        final bytes = snapshot.data;
        if (snapshot.hasError || bytes == null || bytes.isEmpty) {
          return _ErrorBox(
            key: ValueKey('doc-error-${widget.documentationId}'),
            onRetry: _retry,
          );
        }
        final p = context.palette;
        return LayoutBuilder(
          builder: (context, constraints) {
            final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
            final cacheWidth = constraints.maxWidth.isFinite &&
                    constraints.maxWidth > 0
                ? (constraints.maxWidth * devicePixelRatio).ceil()
                : null;

            return SizedBox.expand(
              child: ColoredBox(
                color: p.sunken,
                child: Image.memory(
                  bytes,
                  cacheWidth: cacheWidth,
                  fit: widget.fit,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => _ErrorBox(onRetry: _retry),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _LoadingBox extends StatelessWidget {
  const _LoadingBox({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ColoredBox(
      color: p.sunken,
      child: Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: p.textMuted,
          ),
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Material(
      color: p.sunken,
      child: InkWell(
        onTap: onRetry,
        child: Center(
          child: Semantics(
            button: true,
            label: 'Gagal memuat foto dokumentasi. Ketuk untuk mencoba lagi.',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.broken_image_outlined,
                  size: AppIconSize.lg,
                  color: p.textMuted,
                ),
                const SizedBox(height: 4),
                Text(
                  'Coba lagi',
                  style: text.labelSmall?.copyWith(color: p.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Layar pratinjau ukuran penuh dokumentasi pesanan.
class OrderDocumentationViewerPage extends StatelessWidget {
  const OrderDocumentationViewerPage({
    super.key,
    required this.orderId,
    required this.documentation,
    this.loader,
  });

  final int orderId;
  final OrderDocumentation documentation;
  final DocumentationFileLoader? loader;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      key: ValueKey('documentation-viewer-${documentation.id}'),
      appBar: AppBar(
        title: Text(
          documentation.originalFilename,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ColoredBox(
                color: p.sunken,
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 4,
                  child: SizedBox.expand(
                    child: OrderDocumentationImage(
                      orderId: orderId,
                      documentationId: documentation.id,
                      fit: BoxFit.contain,
                      loader: loader,
                    ),
                  ),
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: AppIconSize.sm,
                    color: p.textMuted,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      documentation.originalFilename,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    formatFileSize(documentation.fileSize),
                    style: text.labelSmall?.copyWith(color: p.textMuted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

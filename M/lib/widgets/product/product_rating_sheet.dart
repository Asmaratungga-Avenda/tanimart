import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../models/product_rating.dart';
import '../../services/api_service.dart';
import 'product_image.dart';

/// Menampilkan sheet untuk memberi atau mengubah rating produk setelah pesanan selesai dikirim.
/// Mengembalikan ringkasan terbaru dari server bila berhasil disimpan.
Future<ProductRatingSummary?> showProductRatingSheet(
  BuildContext context, {
  required int productId,
  required String productName,
  String? productImageUrl,
  ProductRating? initialRating,
}) {
  return showModalBottomSheet<ProductRatingSummary>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: context.palette.card,
    builder: (_) => _ProductRatingSheet(
      productId: productId,
      productName: productName,
      productImageUrl: productImageUrl,
      initialRating: initialRating,
    ),
  );
}

/// Deretan 5 bintang ringkas untuk menampilkan nilai rating pelanggan.
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.value, this.size = 16});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final safe = value.clamp(0, 5).toDouble();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            safe >= i
                ? Icons.star_rounded
                : safe >= i - 0.5
                ? Icons.star_half_rounded
                : Icons.star_outline_rounded,
            size: size,
            color: safe >= i - 0.5 ? p.warning : p.border,
          ),
      ],
    );
  }
}

class _ProductRatingSheet extends StatefulWidget {
  const _ProductRatingSheet({
    required this.productId,
    required this.productName,
    this.productImageUrl,
    this.initialRating,
  });

  final int productId;
  final String productName;
  final String? productImageUrl;
  final ProductRating? initialRating;

  @override
  State<_ProductRatingSheet> createState() => _ProductRatingSheetState();
}

class _ProductRatingSheetState extends State<_ProductRatingSheet> {
  late int _selected;
  late final TextEditingController _reviewController;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialRating?.rating ?? 0;
    _reviewController = TextEditingController(
      text: widget.initialRating?.ulasan ?? '',
    );
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_selected < 1 || _selected > 5) {
      setState(() => _error = 'Pilih jumlah bintang terlebih dahulu.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final summary = await ApiService.submitProductRating(
        widget.productId,
        _selected,
        ulasan: _reviewController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(summary);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Rating belum dapat dikirim. Silakan coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final editing = widget.initialRating != null;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                editing ? 'Ubah Rating Produk' : 'Beri Rating Produk',
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  if ((widget.productImageUrl ?? '').trim().isNotEmpty) ...[
                    SizedBox(
                      width: 44,
                      height: 44,
                      child: ProductImage(
                        url: widget.productImageUrl,
                        cacheWidth: 132,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: Text(
                      widget.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium?.copyWith(color: p.textSecondary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('Berapa bintang untuk produk ini?', style: text.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var star = 1; star <= 5; star++)
                    IconButton(
                      key: ValueKey<String>('rating-star-$star'),
                      tooltip: 'Bintang $star',
                      onPressed: _submitting
                          ? null
                          : () => setState(() => _selected = star),
                      icon: Icon(
                        star <= _selected
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 34,
                        color: star <= _selected ? p.warning : p.border,
                      ),
                    ),
                ],
              ),
              Center(
                child: Text(
                  _selected == 0
                      ? 'Pilih 1 sampai 5 bintang'
                      : '$_selected dari 5 bintang',
                  style: text.bodySmall?.copyWith(color: p.textSecondary),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _reviewController,
                enabled: !_submitting,
                maxLines: 4,
                minLines: 2,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Ulasan (opsional)',
                  hintText: 'Ceritakan kesegaran, rasa, atau pengalaman Anda.',
                  alignLabelWithHint: true,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _error!,
                  style: text.bodySmall?.copyWith(color: p.danger),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submit,
                      icon: _submitting
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.onBrand,
                              ),
                            )
                          : const Icon(Icons.send_rounded, size: 18),
                      label: Text(
                        _submitting
                            ? 'Mengirim...'
                            : editing
                            ? 'Simpan Rating'
                            : 'Kirim Rating',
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

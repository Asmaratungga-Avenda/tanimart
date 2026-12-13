import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/formatters.dart';
import '../models/product.dart';
import 'motion/spring_press.dart';
import 'motion/staggered_entrance.dart';
import 'product_image.dart';

/// Kartu produk: foto sebagai fokus, nama dua baris, harga tegas, dan satu
/// tombol tambah. Informasi sekunder dibuat tenang agar harga tetap menonjol.
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    required this.onAdd,
    this.adding = false,
    this.heroTag,
  });

  final Product product;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final bool adding;
  final Object? heroTag;

  static const double _imageAspect = 1.0;
  static const double _contentHeight = 120;
  static const double _radius = AppRadius.lg;

  /// Tinggi kartu untuk lebar tertentu; ikut skala teks agar tidak overflow.
  static double extentFor(double width, double textScale) =>
      width / _imageAspect + _contentHeight * textScale;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final available = product.isAvailable;
    final scale = MediaQuery.textScalerOf(context).scale(1.0);
    final screenWidth = MediaQuery.of(context).size.width;

    final lowStock = available && product.stok <= 5;
    final imageCacheWidth = (screenWidth * 0.5).round().clamp(240, 800);

    return SpringPress(
      scale: 0.985,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_radius),
          boxShadow: [
            BoxShadow(
              color: p.shadow,
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: p.card,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_radius),
            side: BorderSide(color: p.border),
          ),
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: _imageAspect,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ProductImage(
                        url: product.foto,
                        cacheWidth: imageCacheWidth,
                        heroTag: heroTag,
                      ),
                      if (!available)
                        ColoredBox(color: p.background.withValues(alpha: 0.62)),
                      if (!available)
                        Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: p.card,
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              border: Border.all(color: p.border),
                            ),
                            child: Text(
                              'Stok habis',
                              style: text.labelSmall?.copyWith(
                                color: p.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                      else if (lowStock)
                        Positioned(
                          left: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.card.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              'Sisa ${product.stok}',
                              style: text.labelSmall?.copyWith(
                                color: p.warning,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.nama,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontSize: (13.5 * scale).clamp(12, 17),
                            height: 1.3,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'per ${product.satuanJual}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelSmall?.copyWith(
                            color: p.textMuted,
                            fontSize: (11 * scale).clamp(10, 13),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs + 2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                formatRupiah(product.harga),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleSmall?.copyWith(
                                  color: p.brandText,
                                  fontWeight: FontWeight.w600,
                                  fontSize: (14 * scale).clamp(12, 17),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            _AddButton(
                              enabled: available,
                              loading: adding,
                              onTap: onAdd,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.enabled,
    required this.loading,
    required this.onTap,
  });

  final bool enabled;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final active = enabled && !loading;
    return SpringPress(
      scale: 0.9,
      enabled: active,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: 'Tambah ke keranjang',
        child: Material(
          color: enabled ? p.brand : p.sunken,
          borderRadius: BorderRadius.circular(AppRadius.sm + 2),
          child: InkWell(
            onTap: active ? onTap : null,
            borderRadius: BorderRadius.circular(AppRadius.sm + 2),
            child: SizedBox(
              width: 36,
              height: 36,
              child: Center(
                child: AnimatedSwitcher(
                  duration: AppMotion.micro,
                  child: loading
                      ? SizedBox(
                          key: const ValueKey<String>('loading'),
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.onBrand,
                          ),
                        )
                      : Icon(
                          key: const ValueKey<String>('idle'),
                          Icons.add_rounded,
                          size: AppIconSize.md,
                          color: enabled ? p.onBrand : p.textMuted,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grid dua kolom (tiga di layar lebar) dengan tinggi kartu pasti.
class SliverProductGrid extends StatelessWidget {
  const SliverProductGrid({
    super.key,
    required this.products,
    required this.onOpen,
    required this.onAdd,
    required this.isAdding,
    this.heroPrefix = 'grid',
    this.staggerPrefix = 'grid',
  });

  final List<Product> products;
  final ValueChanged<Product> onOpen;
  final ValueChanged<Product> onAdd;
  final bool Function(int productId) isAdding;

  /// Awalan tag Hero agar tidak bentrok bila produk yang sama muncul di
  /// beberapa bagian halaman.
  final String heroPrefix;

  /// Awalan kunci stagger agar animasi hanya berulang saat susunan berubah.
  final String staggerPrefix;

  static const double _gap = 14;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.crossAxisExtent;
        final columns = width >= 560 ? 3 : 2;
        final cardWidth = (width - _gap * (columns - 1)) / columns;
        final scale = MediaQuery.textScalerOf(context).scale(1);

        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: _gap,
            crossAxisSpacing: _gap,
            mainAxisExtent: ProductCard.extentFor(cardWidth, scale),
          ),
          delegate: SliverChildBuilderDelegate((context, index) {
            final product = products[index];
            return StaggeredEntrance(
              key: ValueKey<int>(product.id),
              index: index,
              playKey: '$staggerPrefix-${product.id}',
              child: ProductCard(
                product: product,
                adding: isAdding(product.id),
                heroTag: '$heroPrefix-${product.id}',
                onTap: () => onOpen(product),
                onAdd: () => onAdd(product),
              ),
            );
          }, childCount: products.length),
        );
      },
    );
  }
}

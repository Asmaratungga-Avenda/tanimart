import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/category_icon.dart';
import '../core/utils/formatters.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import 'motion/spring_press.dart';
import 'motion/staggered_entrance.dart';
import 'product_image.dart';

/// Warna label kategori. Warna tetap terang agar lencana kecil tetap terbaca
/// di atas foto produk, termasuk pada mode gelap.
({Color background, Color foreground}) productCategoryTone(
  AppPalette p,
  String category,
) {
  final n = category.toLowerCase();
  if (n.contains('sayur')) return (background: p.brand, foreground: p.onBrand);
  if (n.contains('buah')) {
    return (background: const Color(0xFFF2994A), foreground: Colors.white);
  }
  if (n.contains('bahan') ||
      n.contains('pokok') ||
      n.contains('sembako') ||
      n.contains('beras') ||
      n.contains('pangan')) {
    return (
      background: const Color(0xFFF2C94C),
      foreground: const Color(0xFF3A2A00),
    );
  }
  if (n.contains('protein') ||
      n.contains('daging') ||
      n.contains('ikan') ||
      n.contains('telur')) {
    return (background: const Color(0xFF7FA8E8), foreground: Colors.white);
  }
  if (n.contains('bumbu') || n.contains('rempah')) {
    return (background: const Color(0xFFB18AD6), foreground: Colors.white);
  }
  return (background: p.brandSoft, foreground: p.brandText);
}

/// Latar area foto: semburat pastel kategori di mode terang, permukaan netral
/// di mode gelap.
Color productImageTint(BuildContext context, String category) {
  final p = context.palette;
  if (Theme.of(context).brightness == Brightness.dark) return p.sunken;
  return productCategoryTone(p, category).background.withValues(alpha: 0.16);
}

/// Ikon samar di belakang foto sebagai penanda kategori bila foto belum ada.
Widget productImagePlaceholder(
  BuildContext context,
  String category, {
  double size = 46,
}) {
  final tone = productCategoryTone(context.palette, category);
  return Center(
    child: Icon(
      categoryIcon(category),
      size: size,
      color: tone.background.withValues(alpha: 0.5),
    ),
  );
}

/// Lencana kategori kecil di sudut foto produk.
class ProductCategoryBadge extends StatelessWidget {
  const ProductCategoryBadge({super.key, required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    final tone = productCategoryTone(context.palette, category);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(categoryIcon(category), size: 12, color: tone.foreground),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              category.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: tone.foreground,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                height: 1.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu produk: foto sebagai fokus, lencana kategori, nama, harga tegas,
/// dan tombol tambah limau. Informasi sekunder dibuat tenang agar harga
/// tetap menonjol.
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
  static const double _contentHeight = 126;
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
              blurRadius: 18,
              offset: const Offset(0, 6),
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
                      ColoredBox(
                        color: productImageTint(context, product.kategori),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            productImagePlaceholder(context, product.kategori),
                            ProductImage(
                              url: product.foto,
                              assetPath: productAsset(
                                product.nama,
                                category: product.kategori,
                              ),
                              cacheWidth: imageCacheWidth,
                              heroTag: heroTag,
                            ),
                          ],
                        ),
                      ),
                      if (!available)
                        ColoredBox(color: p.background.withValues(alpha: 0.6)),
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
                        ),
                      Positioned(
                        left: 9,
                        top: 9,
                        right: lowStock ? 64 : 9,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ProductCategoryBadge(
                            category: product.kategori,
                          ),
                        ),
                      ),
                      if (lowStock)
                        Positioned(
                          right: 9,
                          top: 9,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.card.withValues(alpha: 0.95),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              'Sisa ${product.stok}',
                              style: text.labelSmall?.copyWith(
                                color: p.warning,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.nama,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall?.copyWith(
                            fontSize: (13.5 * scale).clamp(12, 17),
                            height: 1.28,
                          ),
                        ),
                        const Spacer(),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formatRupiah(product.harga),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.titleSmall?.copyWith(
                                      color: p.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: (15.5 * scale).clamp(13, 18),
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '/ ${product.satuanJual}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.labelSmall?.copyWith(
                                      color: p.textMuted,
                                      fontSize: (10.5 * scale).clamp(10, 12),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            AddToCartButton(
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

/// Kartu produk ringkas untuk rel horizontal "Pilihan Hari Ini".
class ProductRailCard extends StatelessWidget {
  const ProductRailCard({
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

  static const double width = 158;
  static const double height = 214;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final available = product.isAvailable;
    final lowStock = available && product.stok <= 5;

    return SizedBox(
      width: width,
      height: height,
      child: SpringPress(
        scale: 0.985,
        child: Material(
          color: p.card,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: p.border),
          ),
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 112,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: productImageTint(context, product.kategori),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            productImagePlaceholder(
                              context,
                              product.kategori,
                              size: 40,
                            ),
                            ProductImage(
                              url: product.foto,
                              assetPath: productAsset(
                                product.nama,
                                category: product.kategori,
                              ),
                              cacheWidth: 360,
                              heroTag: heroTag,
                            ),
                          ],
                        ),
                      ),
                      if (!available)
                        ColoredBox(color: p.background.withValues(alpha: 0.6)),
                      Positioned(
                        left: 8,
                        top: 8,
                        right: lowStock ? 54 : 8,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ProductCategoryBadge(
                            category: product.kategori,
                          ),
                        ),
                      ),
                      if (lowStock)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: p.card.withValues(alpha: 0.95),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                            ),
                            child: Text(
                              'Sisa ${product.stok}',
                              style: text.labelSmall?.copyWith(
                                color: p.warning,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      if (!available)
                        Center(
                          child: Text(
                            'Stok habis',
                            style: text.labelSmall?.copyWith(
                              color: p.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(11, 9, 9, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.nama,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleSmall,
                        ),
                        const Spacer(),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formatRupiah(product.harga),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.titleSmall?.copyWith(
                                      color: p.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '/ ${product.satuanJual}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: text.labelSmall?.copyWith(
                                      color: p.textMuted,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AddToCartButton(
                              enabled: available,
                              loading: adding,
                              onTap: onAdd,
                              size: 32,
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

/// Tombol tambah berbentuk lingkaran limau dengan ikon plus gelap.
class AddToCartButton extends StatelessWidget {
  const AddToCartButton({
    super.key,
    required this.enabled,
    required this.loading,
    required this.onTap,
    this.size = 38,
  });

  final bool enabled;
  final bool loading;
  final VoidCallback onTap;
  final double size;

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
          color: enabled ? BrandColors.lime : p.sunken,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: active ? onTap : null,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: size,
              height: size,
              child: Center(
                child: AnimatedSwitcher(
                  duration: AppMotion.micro,
                  child: loading
                      ? SizedBox(
                          key: const ValueKey<String>('loading'),
                          width: size * 0.42,
                          height: size * 0.42,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF1B2E12),
                          ),
                        )
                      : Icon(
                          key: const ValueKey<String>('idle'),
                          Icons.add_rounded,
                          size: size * 0.55,
                          color: enabled
                              ? const Color(0xFF1B2E12)
                              : p.textMuted,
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
    this.heroPrefix = 'grid',
    this.staggerPrefix = 'grid',
  });

  final List<Product> products;
  final ValueChanged<Product> onOpen;
  final ValueChanged<Product> onAdd;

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
            return Selector<CartProvider, bool>(
              selector: (_, cart) => cart.isAdding(product.id),
              builder: (context, adding, _) => StaggeredEntrance(
                key: ValueKey<int>(product.id),
                index: index,
                playKey: '$staggerPrefix-${product.id}',
                child: ProductCard(
                  product: product,
                  adding: adding,
                  heroTag: '$heroPrefix-${product.id}',
                  onTap: () => onOpen(product),
                  onAdd: () => onAdd(product),
                ),
              ),
            );
          }, childCount: products.length),
        );
      },
    );
  }
}

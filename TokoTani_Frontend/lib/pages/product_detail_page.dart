import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/cart_actions.dart';
import '../core/utils/formatters.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/product_detail_provider.dart';
import '../providers/product_provider.dart';
import '../widgets/inline_banner.dart';
import '../widgets/motion/morph_action_button.dart';
import '../widgets/motion/spring_press.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image.dart';
import '../widgets/quantity_selector.dart';
import '../widgets/state_views.dart';
import 'checkout_page.dart';

/// Detail produk. Data awal dipakai langsung, lalu disegarkan dari API agar stok akurat.
class ProductDetailPage extends StatelessWidget {
  const ProductDetailPage({
    super.key,
    required this.productId,
    this.initialProduct,
    this.heroTag,
  });

  final int productId;
  final Product? initialProduct;

  /// Tag Hero dari foto asal. Null bila tidak ada sumber yang cocok.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final catalog = context.read<ProductProvider>();
    return ChangeNotifierProvider(
      create: (_) =>
          ProductDetailProvider(productId, catalog, initialProduct)..load(),
      child: _ProductDetailView(heroTag: heroTag),
    );
  }
}

class _ProductDetailView extends StatelessWidget {
  const _ProductDetailView({this.heroTag});

  final Object? heroTag;

  void _openCart(BuildContext context) {
    context.read<NavigationProvider>().select(AppTab.cart);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _buyNow(
    BuildContext context,
    ProductDetailProvider detail,
    Product product,
  ) async {
    if (detail.isBuying) return;
    detail.setBuying(true);
    final navigator = Navigator.of(context);
    final ok = await addProductToCart(
      context,
      product,
      quantity: detail.quantity,
      announce: false,
    );
    if (!context.mounted) return;
    detail.setBuying(false);
    if (ok) {
      await navigator.push(
        AppRoute<void>(builder: (_) => const CheckoutPage()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = context.watch<ProductDetailProvider>();
    final product = detail.product;
    final cart = context.watch<CartProvider>();

    if (product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Produk')),
        body: detail.isLoading
            ? const LoadingView()
            : ErrorView(
                message: detail.error ?? 'Produk tidak ditemukan.',
                onRetry: detail.load,
              ),
      );
    }

    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final available = product.isAvailable;
    final adding = cart.isAdding(product.id);
    final total = product.hargaTampil * detail.quantity;

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: detail.load,
              edgeOffset: 80,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Stack(
                      children: [
                        AspectRatio(
                          aspectRatio: 1.02,
                          child: ColoredBox(
                            color: productImageTint(context, product.kategori),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                productImagePlaceholder(
                                  context,
                                  product.kategori,
                                  size: 96,
                                ),
                                ProductImage(
                                  url: product.foto,
                                  cacheWidth: 900,
                                  height: double.infinity,
                                  width: double.infinity,
                                  heroTag: heroTag,
                                ),
                              ],
                            ),
                          ),
                        ),
                        SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            child: Row(
                              children: [
                                _RoundIconButton(
                                  icon: Icons.arrow_back_rounded,
                                  tooltip: 'Kembali',
                                  onTap: () => Navigator.of(context).maybePop(),
                                ),
                                const Spacer(),
                                _RoundIconButton(
                                  icon: Icons.shopping_bag_outlined,
                                  tooltip: 'Buka keranjang',
                                  badge: cart.badgeCount,
                                  onTap: () => _openCart(context),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Transform.translate(
                      offset: const Offset(0, -24),
                      child: Container(
                        decoration: BoxDecoration(
                          color: p.background,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(AppRadius.sheet),
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (detail.refreshWarning != null) ...[
                              InlineBanner(
                                message: detail.refreshWarning!,
                                icon: Icons.info_outline_rounded,
                                actionLabel: 'Muat ulang',
                                onAction: detail.load,
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                ProductCategoryBadge(
                                  category: product.kategori,
                                ),
                                if (product.isPromo)
                                  const _Tag(
                                    label: 'Diskon aktif',
                                    tone: _TagTone.promo,
                                  ),
                                if (product.isKenaikanHarga && !product.isPromo)
                                  const _Tag(
                                    label: 'Harga naik 10%',
                                    tone: _TagTone.warning,
                                  ),
                                if (product.mudahRusak)
                                  _Tag(
                                    label: 'Mudah rusak',
                                    tone: _TagTone.warning,
                                  ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(product.nama, style: text.headlineSmall),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        formatRupiah(product.hargaTampil),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.headlineSmall?.copyWith(
                                          color: product.isPromo
                                              ? const Color(0xFFE76F51)
                                              : p.brandText,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      if (product.isPromo)
                                        Text(
                                          formatRupiah(product.harga),
                                          style: text.bodySmall?.copyWith(
                                            color: p.textMuted,
                                            decoration:
                                                TextDecoration.lineThrough,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 4,
                                    bottom: 3,
                                  ),
                                  child: Text(
                                    '/${product.satuanJual}',
                                    style: text.bodyMedium?.copyWith(
                                      color: p.textMuted,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                _StockPill(product: product),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            Row(
                              children: [
                                Expanded(
                                  child: _InfoTile(
                                    label: 'Kategori',
                                    value: product.kategori,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: _InfoTile(
                                    label: 'Satuan',
                                    value: product.satuanJual,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Row(
                              children: [
                                Expanded(
                                  child: _InfoTile(
                                    label: 'Stok',
                                    value:
                                        '${product.stok} ${product.satuanJual}',
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: _InfoTile(
                                    label: 'Kondisi',
                                    value: product.mudahRusak
                                        ? 'Perlu segera dipakai'
                                        : 'Tahan disimpan',
                                  ),
                                ),
                              ],
                            ),
                            if ((product.deskripsi ?? '')
                                .trim()
                                .isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.xxl),
                              Text('Tentang produk', style: text.titleMedium),
                              const SizedBox(height: AppSpacing.sm),
                              Text(
                                product.deskripsi!.trim(),
                                style: text.bodyMedium?.copyWith(
                                  color: p.textSecondary,
                                  height: 1.6,
                                ),
                              ),
                            ],
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _BottomBar(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Jumlah',
                          style: text.labelSmall?.copyWith(color: p.textMuted),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        QuantitySelector(
                          value: detail.quantity,
                          max: available ? product.stok : 1,
                          onChanged: available ? detail.setQuantity : (_) {},
                        ),
                      ],
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Total',
                          style: text.labelSmall?.copyWith(color: p.textMuted),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        AnimatedSwitcher(
                          duration: AppMotion.micro,
                          switchInCurve: AppMotion.springCurve,
                          switchOutCurve: AppMotion.exitCurve,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                  scale: Tween<double>(
                                    begin: 0.92,
                                    end: 1,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: Text(
                            formatRupiah(total),
                            key: ValueKey<int>(total),
                            style: text.titleMedium?.copyWith(
                              color: p.brandText,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                MorphActionButton(
                  label: available ? 'Tambah ke Keranjang' : 'Stok Habis',
                  icon: available ? Icons.add_shopping_cart_rounded : null,
                  loadingLabel: 'Menambahkan',
                  successLabel: 'Masuk keranjang',
                  enabled: available && !detail.isBuying,
                  onPressed: available
                      ? () => addProductToCart(
                          context,
                          product,
                          quantity: detail.quantity,
                        )
                      : null,
                ),
                if (available)
                  TextButton.icon(
                    onPressed: adding || detail.isBuying
                        ? null
                        : () => _buyNow(context, detail, product),
                    icon: const Icon(Icons.bolt_rounded, size: 18),
                    label: const Text('Beli sekarang'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: child,
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: p.shadow,
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: SpringPress(
              scale: 0.92,
              child: Material(
                color: p.surface.withValues(alpha: 0.94),
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: onTap,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Icon(icon, color: p.textPrimary, size: 22),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: -2,
            right: -2,
            child: AnimatedSwitcher(
              duration: AppMotion.micro,
              switchInCurve: AppMotion.springCurve,
              switchOutCurve: AppMotion.exitCurve,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(scale: animation, child: child),
              ),
              child: badge > 0
                  ? Container(
                      key: ValueKey<int>(badge),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.error,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        badge > 99 ? '99+' : '$badge',
                        style: TextStyle(
                          color: scheme.onError,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(key: ValueKey<String>('empty')),
            ),
          ),
        ],
      ),
    );
  }
}

class _StockPill extends StatelessWidget {
  const _StockPill({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final available = product.isAvailable;
    final low = available && product.stok <= 5;
    final (bg, fg, label) = !available
        ? (p.neutralSoft, p.neutral, 'Stok habis')
        : low
        ? (p.warningSoft, p.warning, 'Sisa ${product.stok}')
        : (p.successSoft, p.success, 'Tersedia');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

enum _TagTone { neutral, warning, promo }

class _Tag extends StatelessWidget {
  const _Tag({required this.label, this.tone = _TagTone.neutral});

  final String label;
  final _TagTone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (tone) {
      _TagTone.warning => (p.warningSoft, p.warning),
      _TagTone.promo => (
        const Color(0xFFE76F51).withValues(alpha: 0.12),
        const Color(0xFFE76F51),
      ),
      _ => (p.sunken, p.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 66),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.labelSmall?.copyWith(color: p.textMuted)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            value.isEmpty ? '-' : value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

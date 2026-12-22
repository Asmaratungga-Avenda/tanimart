import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/formatters.dart';
import '../core/utils/ui.dart';
import '../models/cart_item.dart';
import '../providers/cart_provider.dart';
import '../providers/navigation_provider.dart';
import '../widgets/app/app_button.dart';
import '../widgets/app/app_card.dart';
import '../widgets/app/app_logo.dart';
import '../widgets/app/bottom_action_bar.dart';
import '../widgets/status/inline_banner.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../helpers/product_asset_helper.dart';
import '../widgets/product/quantity_selector.dart';
import '../widgets/product/select_checkbox.dart';
import '../widgets/status/state_views.dart';
import 'checkout_page.dart';
import 'product_detail_page.dart';

/// Keranjang. Isi dan subtotal selalu dari server; Flutter tidak menghitung
/// total transaksi. Pengguna memilih baris yang ingin dibeli, dan hanya baris
/// terpilih yang dibawa ke checkout.
class CartPage extends StatefulWidget {
  const CartPage({super.key, this.showBackButton = false});

  final bool showBackButton;

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  bool _navigating = false;

  /// Item yang sedang diciutkan setelah tombol hapus ditekan.
  final Set<int> _collapsing = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<CartProvider>().loadIfStale();
    });
  }

  Future<void> _checkout() async {
    if (_navigating) return;
    _navigating = true;
    await Navigator.of(
      context,
    ).push(AppRoute<void>(builder: (_) => const CheckoutPage()));
    _navigating = false;
  }

  Future<void> _change(CartProvider cart, CartItem item, int quantity) async {
    final error = await cart.updateItem(item.id, quantity);
    if (error != null && mounted) showAppSnack(context, error, error: true);
  }

  Future<void> _remove(CartProvider cart, CartItem item) async {
    if (_collapsing.contains(item.id)) return;
    setState(() => _collapsing.add(item.id));
    // Biarkan baris menciut lebih dulu, baru minta server menghapus. Dengan
    // begitu baris tidak hilang mendadak saat API merespons sangat cepat.
    await Future<void>.delayed(AppMotion.exit);
    if (!mounted) return;
    final error = await cart.removeItem(item.id);
    if (!mounted) return;
    setState(() => _collapsing.remove(item.id));
    if (error != null) showAppSnack(context, error, error: true);
  }

  Future<void> _clear(CartProvider cart) async {
    final ok = await confirmDialog(
      context,
      title: 'Kosongkan keranjang?',
      message: 'Semua produk di keranjang akan dihapus.',
      confirmLabel: 'Kosongkan',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await cart.clearCart();
    if (error != null && mounted) showAppSnack(context, error, error: true);
  }

  void _openProduct(CartItem item) {
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => ProductDetailPage(productId: item.produkId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    Widget body;
    if (!cart.hasLoaded && cart.isLoading) {
      body = const LoadingView();
    } else if (!cart.hasLoaded && cart.errorMessage != null) {
      body = RefreshIndicator(
        onRefresh: cart.loadCart,
        child: ErrorView(message: cart.errorMessage!, onRetry: cart.loadCart),
      );
    } else if (cart.isEmpty) {
      body = RefreshIndicator(
        onRefresh: cart.loadCart,
        child: EmptyView(
          icon: Icons.shopping_basket_outlined,
          title: 'Keranjang masih kosong',
          message: 'Yuk, pilih produk segar favoritmu dulu.',
          actionLabel: 'Mulai Belanja',
          onAction: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            context.read<NavigationProvider>().select(AppTab.products);
          },
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: cart.loadCart,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
          itemCount: cart.items.length + (cart.errorMessage != null ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
          itemBuilder: (context, index) {
            if (cart.errorMessage != null) {
              if (index == 0) {
                return InlineBanner(
                  message: cart.errorMessage!,
                  icon: Icons.info_outline_rounded,
                  actionLabel: 'Muat ulang',
                  onAction: cart.loadCart,
                );
              }
              index -= 1;
            }
            final item = cart.items[index];
            return StaggeredEntrance(
              key: ValueKey<int>(item.id),
              index: index,
              playKey: 'cart-${item.id}',
              child: _CartTile(
                item: item,
                selected: cart.isSelected(item.id),
                busy: cart.isItemBusy(item.id),
                collapsing: _collapsing.contains(item.id),
                onToggle: () => cart.toggleSelection(item.id),
                onOpen: () => _openProduct(item),
                onQuantity: (q) => _change(cart, item, q),
                onRemove: () => _remove(cart, item),
              ),
            );
          },
        ),
      );
    }

    final showSummary = cart.hasLoaded && !cart.isEmpty;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        titleSpacing: widget.showBackButton ? 0 : 20,
        title: widget.showBackButton
            ? Text(
                cart.isEmpty ? 'Keranjang' : 'Keranjang (${cart.items.length})',
              )
            : AppBarBrandTitle(
                cart.isEmpty
                    ? 'Keranjang'
                    : 'Keranjang (${cart.items.length})',
              ),
        actions: [
          if (showSummary)
            TextButton(
              onPressed: cart.isMutating ? null : () => _clear(cart),
              child: const Text('Kosongkan'),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: body),
          if (showSummary)
            BottomActionBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      SelectCheckbox(
                        selected: cart.isAllSelected,
                        indeterminate: cart.isPartiallySelected,
                        enabled: cart.hasSelectableItems && !cart.isMutating,
                        label: 'Pilih semua produk',
                        onTap: () => cart.isAllSelected
                            ? cart.clearSelection()
                            : cart.selectAll(),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      InkWell(
                        onTap: cart.hasSelectableItems && !cart.isMutating
                            ? () => cart.isAllSelected
                                  ? cart.clearSelection()
                                  : cart.selectAll()
                            : null,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            'Pilih Semua',
                            style: text.labelMedium?.copyWith(
                              color: cart.hasSelectableItems
                                  ? p.textPrimary
                                  : p.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Flexible(
                        child: AnimatedSwitcher(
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
                            formatRupiah(cart.selectedSubtotal),
                            key: ValueKey<int>(cart.selectedSubtotal),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.end,
                            style: text.titleLarge?.copyWith(
                              color: p.brandText,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Total ${cart.selectedCount} produk '
                          '(${cart.selectedQuantity} item) · ongkir dihitung saat checkout',
                          maxLines: 2,
                          style: text.labelSmall?.copyWith(color: p.textMuted),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: cart.hasSelection
                        ? 'Checkout (${cart.selectedCount})'
                        : 'Pilih produk dulu',
                    icon: Icons.arrow_forward_rounded,
                    onPressed:
                        cart.isMutating ||
                            cart.isLoading ||
                            !cart.hasSelection
                        ? null
                        : _checkout,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CartTile extends StatelessWidget {
  const _CartTile({
    required this.item,
    required this.selected,
    required this.busy,
    required this.collapsing,
    required this.onToggle,
    required this.onOpen,
    required this.onQuantity,
    required this.onRemove,
  });

  final CartItem item;
  final bool selected;
  final bool busy;
  final bool collapsing;
  final VoidCallback onToggle;
  final VoidCallback onOpen;
  final ValueChanged<int> onQuantity;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final maxed = item.jumlah >= item.stok;
    final outOfStock = item.isOutOfStock;

    return ClipRect(
      child: AnimatedAlign(
        alignment: Alignment.topCenter,
        heightFactor: collapsing ? 0 : 1,
        duration: AppMotion.exit,
        curve: AppMotion.exitCurve,
        child: AnimatedOpacity(
          opacity: collapsing ? 0 : 1,
          duration: AppMotion.exit,
          curve: AppMotion.exitCurve,
          child: AnimatedContainer(
            duration: AppMotion.micro,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(
                color: selected ? p.accent : Colors.transparent,
                width: 1.4,
              ),
            ),
            child: AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 28),
                    child: SelectCheckbox(
                      selected: selected,
                      enabled: !outOfStock,
                      label: 'Pilih ${item.nama}',
                      onTap: onToggle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  InkWell(
                    onTap: onOpen,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: SizedBox(
                        width: 80,
                        height: 80,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? p.sunken
                                  : p.brandSoft,
                              child: Center(
                                child: Icon(
                                  Icons.shopping_basket_outlined,
                                  size: 30,
                                  color: p.brand.withValues(alpha: 0.28),
                                ),
                              ),
                            ),
                            ProductAssetHelper.buildImage(
                              nama: item.nama,
                              kategori: null,
                              imagePath: item.foto,
                              cacheWidth: 400,
                            ),
                            if (outOfStock)
                              ColoredBox(
                                color: p.background.withValues(alpha: 0.6),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.nama,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.titleSmall,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            InkResponse(
                              onTap: busy ? null : onRemove,
                              radius: 18,
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Icon(
                                  Icons.delete_outline_rounded,
                                  size: 19,
                                  color: busy
                                      ? p.textSecondary.withValues(alpha: 0.4)
                                      : p.textMuted,
                                  semanticLabel: 'Hapus ${item.nama}',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatRupiah(item.harga)} / ${item.satuanJual}',
                          style: text.bodySmall?.copyWith(color: p.textMuted),
                        ),
                        if (outOfStock) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Stok habis — tidak bisa dipilih',
                            style: text.labelSmall?.copyWith(color: p.danger),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm + 2),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            QuantitySelector(
                              compact: true,
                              value: item.jumlah,
                              max: item.stok > 0 ? item.stok : null,
                              busy: busy || outOfStock,
                              onChanged: onQuantity,
                            ),
                            const Spacer(),
                            if (maxed && !outOfStock)
                              Padding(
                                padding: const EdgeInsets.only(
                                  right: AppSpacing.sm,
                                ),
                                child: Text(
                                  'Maks.',
                                  style: text.labelSmall?.copyWith(
                                    color: p.warning,
                                  ),
                                ),
                              ),
                            Flexible(
                              child: AnimatedSwitcher(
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
                                  formatRupiah(item.subtotal),
                                  key: ValueKey<int>(item.subtotal),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.end,
                                  style: text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: selected
                                        ? p.textPrimary
                                        : p.textMuted,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

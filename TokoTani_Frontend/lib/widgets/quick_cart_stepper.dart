import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/ui.dart';
import '../models/cart_item.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import 'motion/spring_press.dart';

/// Kontrol `-` / jumlah / `+` untuk mengatur jumlah produk di keranjang.
///
/// `+` menambah produk ke keranjang atau menaikkan jumlahnya, sedangkan `-`
/// mengurangi jumlah dan menghapus baris saat jumlah tersisa satu.
class QuickCartStepper extends StatelessWidget {
  const QuickCartStepper({
    super.key,
    required this.product,
    this.size = 34,
    this.expand = false,
  });

  final Product product;
  final double size;

  /// Bila true, stepper membentang penuh dengan latar pil agar rapi di kartu.
  final bool expand;

  CartItem? _findItem(CartProvider cart) {
    for (final item in cart.items) {
      if (item.produkId == product.id) return item;
    }
    return null;
  }

  Future<void> _increase(
    BuildContext context,
    CartProvider cart,
    CartItem? item,
  ) async {
    final error = item == null
        ? await cart.addItem(product.id, 1)
        : await cart.updateItem(item.id, item.jumlah + 1);
    if (!context.mounted || error == null) return;
    showAppSnack(context, error, error: true);
  }

  Future<void> _decrease(
    BuildContext context,
    CartProvider cart,
    CartItem item,
  ) async {
    final error = item.jumlah <= 1
        ? await cart.removeItem(item.id)
        : await cart.updateItem(item.id, item.jumlah - 1);
    if (!context.mounted || error == null) return;
    showAppSnack(context, error, error: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final cart = context.watch<CartProvider>();
    final item = _findItem(cart);
    final quantity = item?.jumlah ?? 0;
    final busy = item != null
        ? cart.isItemBusy(item.id)
        : cart.isAdding(product.id);
    final stock = item?.stok ?? product.stok;
    final canAdd =
        !busy && product.isAvailable && stock > 0 && quantity < stock;
    final canReduce = !busy && item != null && quantity > 0;

    final quantityWidget = Center(
      child: busy
          ? SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: p.brandText,
              ),
            )
          : AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: Text(
                '$quantity',
                key: ValueKey<int>(quantity),
                style: text.titleSmall?.copyWith(
                  fontSize: size <= 28 ? 13 : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
    );

    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        _QtyButton(
          icon: Icons.remove_rounded,
          tooltip: 'Kurangi jumlah ${product.nama}',
          size: size,
          background: expand ? p.card : p.sunken,
          foreground: p.textPrimary,
          onTap: canReduce ? () => _decrease(context, cart, item) : null,
        ),
        if (expand)
          Expanded(child: quantityWidget)
        else
          SizedBox(width: size <= 30 ? 28 : 34, child: quantityWidget),
        _QtyButton(
          icon: Icons.add_rounded,
          tooltip: 'Tambah jumlah ${product.nama}',
          size: size,
          background: p.brand,
          foreground: p.onBrand,
          onTap: canAdd ? () => _increase(context, cart, item) : null,
        ),
      ],
    );

    if (!expand) return row;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: p.sunken,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: p.border),
      ),
      child: row,
    );
  }
}

class _QtyButton extends StatelessWidget {
  const _QtyButton({
    required this.icon,
    required this.tooltip,
    required this.size,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final double size;
  final Color background;
  final Color foreground;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: SpringPress(
        scale: 0.9,
        enabled: enabled,
        child: Material(
          color: enabled ? background : p.neutralSoft,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                icon,
                size: (size * 0.56).clamp(14.0, 18.0),
                color: enabled
                    ? foreground
                    : p.textMuted.withValues(alpha: 0.55),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

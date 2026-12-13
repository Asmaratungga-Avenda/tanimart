import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import 'motion/spring_press.dart';

/// Navigasi bawah lima item. Keranjang berada di tengah sebagai tombol bulat
/// yang sedikit terangkat, sisanya memakai penanda pil tipis saat aktif.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    required this.cartCount,
  });

  final int currentIndex;
  final ValueChanged<int> onSelected;
  final int cartCount;

  static const double _barHeight = 66;
  static const double _bump = 14;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    Widget item(int index, IconData icon, IconData activeIcon, String label) {
      final selected = currentIndex == index;
      final color = selected ? p.brandText : p.textSecondary;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: label,
          child: InkWell(
            onTap: () => onSelected(index),
            child: SizedBox(
              height: _barHeight,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: AppMotion.interaction,
                    curve: AppMotion.springCurve,
                    width: 46,
                    height: 28,
                    decoration: BoxDecoration(
                      color: selected ? p.brandSoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Icon(
                      selected ? activeIcon : icon,
                      size: 22,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.labelSmall?.copyWith(
                      fontSize: 10.5,
                      color: color,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final cartSelected = currentIndex == 2;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _barHeight + _bump,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: _barHeight,
                child: Row(
                  children: [
                    item(0, Icons.home_outlined, Icons.home_rounded, 'Beranda'),
                    item(
                      1,
                      Icons.storefront_outlined,
                      Icons.storefront_rounded,
                      'Produk',
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 7),
                          child: Text(
                            'Keranjang',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.labelSmall?.copyWith(
                              fontSize: 10.5,
                              color: cartSelected
                                  ? p.brandText
                                  : p.textSecondary,
                              fontWeight: cartSelected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                    item(
                      3,
                      Icons.receipt_long_outlined,
                      Icons.receipt_long_rounded,
                      'Pesanan',
                    ),
                    item(
                      4,
                      Icons.person_outline_rounded,
                      Icons.person_rounded,
                      'Akun',
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(
                  child: _CartButton(
                    count: cartCount,
                    selected: cartSelected,
                    onTap: () => onSelected(2),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CartButton extends StatelessWidget {
  const _CartButton({
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final scheme = Theme.of(context).colorScheme;
    return SpringPress(
      scale: 0.94,
      child: Semantics(
        button: true,
        selected: selected,
        label: count > 0 ? 'Keranjang, $count produk' : 'Keranjang',
        child: SizedBox(
          width: 62,
          height: 54,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AnimatedContainer(
                duration: AppMotion.interaction,
                curve: AppMotion.springCurve,
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: p.brand,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.surface, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: p.shadow,
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: onTap,
                    customBorder: const CircleBorder(),
                    child: Icon(
                      Icons.shopping_bag_rounded,
                      color: p.onBrand,
                      size: 24,
                    ),
                  ),
                ),
              ),
              if (count > 0)
                Positioned(
                  top: 0,
                  right: 3,
                  child: AnimatedSwitcher(
                    duration: AppMotion.micro,
                    switchInCurve: AppMotion.springCurve,
                    switchOutCurve: AppMotion.exitCurve,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(scale: animation, child: child),
                    ),
                    child: Container(
                      key: ValueKey<int>(count),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.error,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: p.surface, width: 1.5),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        count > 99 ? '99+' : '$count',
                        style: TextStyle(
                          color: scheme.onError,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

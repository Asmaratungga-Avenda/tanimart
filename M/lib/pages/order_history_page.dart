import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/category_icon.dart';
import '../core/utils/formatters.dart';
import '../core/utils/order_status.dart';
import '../models/order.dart';
import '../providers/navigation_provider.dart';
import '../providers/order_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/app_logo.dart';
import '../widgets/filter_pill.dart';
import '../widgets/inline_banner.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../widgets/product_image.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import 'order_detail_page.dart';
import 'order_tracking_page.dart';

enum _OrderFilter { all, waiting, processing, shipping, done }

extension on _OrderFilter {
  String get label => switch (this) {
    _OrderFilter.all => 'Semua',
    _OrderFilter.waiting => 'Menunggu',
    _OrderFilter.processing => 'Diproses',
    _OrderFilter.shipping => 'Dikirim',
    _OrderFilter.done => 'Selesai',
  };

  bool matches(String status) {
    final rank = OrderStatus.rank(status);
    return switch (this) {
      _OrderFilter.all => true,
      _OrderFilter.waiting => rank == 0 || rank == 1,
      _OrderFilter.processing => rank == 2 || rank == 3,
      _OrderFilter.shipping => rank == 4 || rank == 5,
      _OrderFilter.done => rank == 6,
    };
  }
}

/// Riwayat pesanan pelanggan dari server.
class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({super.key, this.showBackButton = false});

  final bool showBackButton;

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  final ValueNotifier<_OrderFilter> _filter = ValueNotifier(_OrderFilter.all);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<OrderProvider>().loadIfStale();
    });
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  void _open(OrderModel order) {
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => OrderDetailPage(orderId: order.id, initialOrder: order),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrderProvider>();

    return ValueListenableBuilder<_OrderFilter>(
      valueListenable: _filter,
      builder: (context, filter, _) {
        final orders = provider.orders
            .where((o) => filter.matches(o.status))
            .toList();

        Widget body;
        if (!provider.hasLoaded && provider.isLoading) {
          body = const LoadingView();
        } else if (!provider.hasLoaded && provider.errorMessage != null) {
          body = RefreshIndicator(
            onRefresh: provider.loadOrders,
            child: ErrorView(
              message: provider.errorMessage!,
              onRetry: provider.loadOrders,
            ),
          );
        } else if (provider.orders.isEmpty) {
          body = RefreshIndicator(
            onRefresh: provider.loadOrders,
            child: EmptyView(
              icon: Icons.receipt_long_outlined,
              title: 'Belum ada pesanan',
              message: 'Pesanan yang Anda buat akan muncul di sini.',
              actionLabel: 'Mulai Belanja',
              onAction: () {
                Navigator.of(context).popUntil((route) => route.isFirst);
                context.read<NavigationProvider>().select(AppTab.products);
              },
            ),
          );
        } else if (orders.isEmpty) {
          body = RefreshIndicator(
            onRefresh: provider.loadOrders,
            child: EmptyView(
              icon: Icons.filter_list_off_rounded,
              title: 'Tidak ada pesanan "${filter.label}"',
              actionLabel: 'Lihat Semua',
              onAction: () => _filter.value = _OrderFilter.all,
            ),
          );
        } else {
          final hasBanner =
              provider.errorMessage != null || provider.isFromCache;
          body = RefreshIndicator(
            onRefresh: provider.loadOrders,
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
              itemCount: orders.length + (hasBanner ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                if (hasBanner) {
                  if (index == 0) {
                    final bannerMsg =
                        provider.errorMessage ??
                        'Menampilkan data tersimpan (offline). Tarik untuk memperbarui.';
                    return InlineBanner(
                      message: bannerMsg,
                      icon: provider.isFromCache
                          ? Icons.cloud_off_rounded
                          : Icons.info_outline_rounded,
                      actionLabel: 'Muat ulang',
                      onAction: provider.loadOrders,
                    );
                  }
                  index -= 1;
                }
                final order = orders[index];
                return StaggeredEntrance(
                  key: ValueKey<int>(order.id),
                  index: index,
                  playKey: 'order-${filter.name}-${order.id}',
                  child: _OrderCard(
                    order: order,
                    onTap: () => _open(order),
                    onTrack: () => Navigator.of(context).push(
                      AppRoute<void>(
                        builder: (_) => OrderTrackingPage(orderId: order.id),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: widget.showBackButton,
            titleSpacing: widget.showBackButton ? 0 : 20,
            title: widget.showBackButton
                ? const Text('Pesanan Saya')
                : const AppBarBrandTitle('Pesanan Saya'),
          ),
          body: Column(
            children: [
              if (provider.orders.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: BrandColors.lime,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${orders.length} pesanan',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: context.palette.textMuted),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                    itemCount: _OrderFilter.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final value = _OrderFilter.values[index];
                      return FilterPill(
                        label: value.label,
                        selected: filter == value,
                        onTap: () => _filter.value = value,
                      );
                    },
                  ),
                ),
              ],
              Expanded(child: body),
            ],
          ),
        );
      },
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onTap,
    required this.onTrack,
  });

  final OrderModel order;
  final VoidCallback onTap;
  final VoidCallback onTrack;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final items = order.items;
    final thumbs = items.take(3).toList();
    final extra = items.length - thumbs.length;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pesanan #${order.id}', style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      formatDateTime(order.createdAt),
                      style: text.labelSmall?.copyWith(color: p.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusBadge.order(order.status),
            ],
          ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                for (final item in thumbs)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: ProductImage(
                        url: item.product?.foto ?? item.fotoProduk,
                        assetPath: productAsset(
                          item.namaProduk,
                          category: item.product?.kategori,
                        ),
                        cacheWidth: 160,
                        borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                      ),
                    ),
                  ),
                if (extra > 0)
                  Text(
                    '+$extra',
                    style: text.labelMedium?.copyWith(color: p.textSecondary),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              items.map((i) => i.namaProduk).take(2).join(', ') +
                  (items.length > 2 ? ', dan ${items.length - 2} lainnya' : ''),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(color: p.textSecondary),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: p.border),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total ${items.length} produk',
                    style: text.labelSmall?.copyWith(color: p.textMuted),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatRupiah(order.totalHarga),
                    style: text.titleMedium?.copyWith(
                      color: p.brandText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: onTrack,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.local_shipping_outlined, size: 16),
                        SizedBox(width: 4),
                        Text('Lacak Pesanan'),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: onTap,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Lihat Detail'),
                        SizedBox(width: 2),
                        Icon(Icons.arrow_forward_rounded, size: 16),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

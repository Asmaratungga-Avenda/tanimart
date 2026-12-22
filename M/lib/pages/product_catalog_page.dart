import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/cart_actions.dart';
import '../core/utils/category_icon.dart';
import '../core/utils/ui.dart';
import '../models/product.dart';
import '../providers/product_provider.dart';
import '../widgets/app/app_logo.dart';
import '../widgets/app/app_search_field.dart';
import '../widgets/product/filter_pill.dart';
import '../widgets/product/product_card.dart';
import '../widgets/status/skeleton.dart';
import '../widgets/status/state_views.dart';
import 'product_detail_page.dart';

/// Katalog: pencarian, filter kategori, urutan, dan grid produk dengan infinite scroll.
class ProductCatalogPage extends StatefulWidget {
  const ProductCatalogPage({super.key, this.showBackButton = false});

  final bool showBackButton;

  @override
  State<ProductCatalogPage> createState() => _ProductCatalogPageState();
}

class _ProductCatalogPageState extends State<ProductCatalogPage> {
  late final ProductProvider _provider;
  late final TextEditingController _search;
  bool _hasInitListener = false;
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _provider = context.read<ProductProvider>();
    _search = TextEditingController(text: _provider.query);
    _provider.addListener(_syncQuery);
    _hasInitListener = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _provider.ensureLoaded();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    if (_hasInitListener) _provider.removeListener(_syncQuery);
    _search.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      _provider.setQuery('');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _provider.setQuery(value);
    });
  }

  void _syncQuery() {
    if (_search.text != _provider.query) _search.text = _provider.query;
  }

  Future<void> _refresh() async {
    final error = await _provider.refresh();
    if (error != null && mounted) showAppSnack(context, error, error: true);
  }

  void _open(Product product) {
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => ProductDetailPage(
          productId: product.id,
          initialProduct: product,
          heroTag: 'catalog-${product.id}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ProductProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final items = provider.filtered;
    final categories = provider.categories;

    Widget body;
    if (provider.all.isEmpty && provider.isLoading) {
      body = const SingleChildScrollView(
        physics: AlwaysScrollableScrollPhysics(),
        child: ProductGridSkeleton(),
      );
    } else if (provider.all.isEmpty && provider.errorMessage != null) {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ErrorView(message: provider.errorMessage!, onRetry: _refresh),
      );
    } else if (provider.all.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: const EmptyView(
          icon: Icons.storefront_outlined,
          title: 'Belum ada produk',
          message: 'Produk akan tampil di sini setelah ditambahkan oleh toko.',
        ),
      );
    } else if (items.isEmpty) {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: EmptyView(
          icon: Icons.search_off_rounded,
          title: 'Produk tidak ditemukan',
          message: 'Coba kata kunci lain atau hapus filter kategori.',
          actionLabel: 'Hapus Filter',
          onAction: provider.clearFilter,
        ),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              sliver: SliverProductGrid(
                products: items,
                heroPrefix: 'catalog',
                staggerPrefix:
                    'catalog-${provider.category ?? 'all'}-${provider.sort.name}',
                onOpen: _open,
                onAdd: (product) => addProductToCart(context, product),
              ),
            ),
            if (provider.isLoadingMore)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            if (!provider.hasMore && provider.all.isNotEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: Text('Semua produk telah dimuat')),
                ),
              ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        titleSpacing: widget.showBackButton ? 0 : 20,
        title: widget.showBackButton
            ? const Text('Semua Produk')
            : const AppBarBrandTitle('Semua Produk'),
        actions: [
          PopupMenuButton<ProductSort>(
            tooltip: 'Urutkan',
            icon: const Icon(Icons.tune_rounded),
            initialValue: provider.sort,
            onSelected: provider.setSort,
            itemBuilder: (_) => const [
              PopupMenuItem(value: ProductSort.none, child: Text('Bawaan')),
              PopupMenuItem(
                value: ProductSort.priceAsc,
                child: Text('Harga terendah'),
              ),
              PopupMenuItem(
                value: ProductSort.priceDesc,
                child: Text('Harga tertinggi'),
              ),
              PopupMenuItem(value: ProductSort.name, child: Text('Nama A-Z')),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
            child: AppSearchField(
              controller: _search,
              hint: 'Cari sayur, buah, atau kebutuhan lainnya...',
              onChanged: _onQueryChanged,
            ),
          ),
          if (categories.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: categories.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    final tone = categoryTone(context, 'Semua');
                    return FilterPill(
                      label: 'Semua',
                      icon: Icons.grid_view_rounded,
                      background: tone.background,
                      foreground: tone.foreground,
                      selected: provider.category == null,
                      onTap: () => provider.setCategory(null),
                    );
                  }
                  final category = categories[index - 1];
                  final tone = categoryTone(context, category.nama);
                  return FilterPill(
                    label: category.nama,
                    icon: categoryIcon(category.nama),
                    imageAsset: categoryAsset(category.nama),
                    background: tone.background,
                    foreground: tone.foreground,
                    selected:
                        provider.category?.toLowerCase() ==
                        category.nama.toLowerCase(),
                    onTap: () => provider.setCategory(category.nama),
                  );
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: AppMotion.micro,
                switchInCurve: AppMotion.enterCurve,
                switchOutCurve: AppMotion.exitCurve,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, -0.25),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: Row(
                  key: ValueKey<int>(items.length),
                  mainAxisSize: MainAxisSize.min,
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
                      '${items.length} produk',
                      style: text.labelMedium?.copyWith(color: p.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (provider.isOffline)
            Container(
              margin: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: p.warningSoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                children: [
                  Icon(Icons.wifi_off_rounded, size: 16, color: p.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode offline — data dari cache terakhir.',
                      style: text.bodySmall?.copyWith(color: p.warning),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

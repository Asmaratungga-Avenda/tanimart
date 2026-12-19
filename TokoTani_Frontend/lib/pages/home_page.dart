import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/utils/cart_actions.dart';
import '../core/utils/ui.dart';
import '../models/banner.dart';
import '../models/category.dart' as category_model;
import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/product_provider.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_search_field.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image.dart';
import '../widgets/section_header.dart';
import '../widgets/state_views.dart';
import 'product_detail_page.dart';

/// Beranda: sapaan, pencarian, kategori, produk terbaru, dan semuanya.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await context.read<ProductProvider>().ensureLoaded();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openCatalog({String? category, String query = ''}) {
    context.read<ProductProvider>().setFilter(category: category, query: query);
    context.read<NavigationProvider>().select(AppTab.products);
  }

  Future<void> _refresh() async {
    final error = await context.read<ProductProvider>().refresh();
    if (!mounted) return;
    context.read<CartProvider>().loadIfStale();
    if (error != null) showAppSnack(context, error, error: true);
  }

  void _open(Product product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailPage(
          productId: product.id,
          initialProduct: product,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = context.select<ProductProvider, List<Product>>((p) => p.all);
    final categories = context.select<ProductProvider, List<category_model.ProductCategory>>(
      (p) => p.categories,
    );
    final banners = context.select<ProductProvider, List<BannerModel>>(
      (p) => p.banners,
    );
    final isLoading = context.select<ProductProvider, bool>((p) => p.isLoading);
    final hasLoaded = context.select<ProductProvider, bool>((p) => p.hasLoaded);
    final error = context.select<ProductProvider, String?>((p) => p.errorMessage);
    final isOffline = context.select<ProductProvider, bool>((p) => p.isOffline);
    final firstName = context.select<AuthProvider, String>((a) => a.firstName);
    final cart = context.watch<CartProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    final latest = products.where((e) => e.isAvailable).toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    final latestRow = latest.take(6).toList();
    final gridProducts = products.take(8).toList();

    Widget content;
    if (!_hasLoaded(products, isLoading, hasLoaded, error)) {
      content = const SliverFillRemaining(
        hasScrollBody: false,
        child: LoadingView(),
      );
    } else if (products.isEmpty && error != null) {
      content = SliverFillRemaining(
        hasScrollBody: false,
        child: ErrorView(
          message: error,
          scrollable: false,
          onRetry: () => context.read<ProductProvider>().refresh(),
        ),
      );
    } else if (products.isEmpty && hasLoaded) {
      content = const SliverFillRemaining(
        hasScrollBody: false,
        child: EmptyView(
          icon: Icons.storefront_outlined,
          title: 'Belum ada produk',
          message: 'Produk akan tampil di sini setelah ditambahkan oleh toko.',
          scrollable: false,
        ),
      );
    } else {
      content = SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Produk Terbaru',
              onAction: () => _openCatalog(),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: ProductCard.extentFor(158, 1),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: latestRow.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final product = latestRow[index];
                  return SizedBox(
                    width: 158,
                    child: ProductCard(
                      key: ValueKey<int>(product.id),
                      product: product,
                      adding: cart.isAdding(product.id),
                      onTap: () => _open(product),
                      onAdd: () => addProductToCart(context, product),
                    ),
                  );
                },
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SectionHeader(
              title: 'Semua Produk',
              onAction: () => _openCatalog(),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverProductGrid(
              products: gridProducts,
              onOpen: _open,
              onAdd: (product) => addProductToCart(context, product),
              isAdding: cart.isAdding,
            ),
          ),
        ],
      );
    }

    final offlineBanner = isOffline
        ? SliverToBoxAdapter(
            child: Container(
              color: p.warningSoft,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.wifi_off_rounded, size: 16, color: p.warning),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode offline — menampilkan data tersimpan terakhir.',
                      style: text.bodySmall?.copyWith(color: p.warning),
                    ),
                  ),
                ],
              ),
            ),
          )
        : const SliverToBoxAdapter(child: SizedBox.shrink());

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              offlineBanner,
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const AppLogo(size: 34),
                      const SizedBox(height: 16),
                      Text(
                        'Halo, $firstName',
                        style: text.bodyMedium?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                      Text('Belanja Segar\nuntuk Keluarga', style: text.headlineSmall),
                      const SizedBox(height: 14),
                      AppSearchField(
                        controller: _search,
                        hint: 'Cari produk di TaniMart...',
                        onSubmitted: (value) =>
                            _openCatalog(query: value.trim()),
                      ),
                      if (banners.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        _PromoBanner(
                          banner: banners.first,
                          onTap: () => _openCatalog(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (categories.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: SizedBox(
                      height: 104,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: categories.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 14),
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          return _CategoryItem(
                            category: category,
                            onTap: () =>
                                _openCatalog(category: category.nama),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              content,
            ],
          ),
        ),
      ),
    );
  }

  bool _hasLoaded(List<Product> products, bool isLoading, bool hasLoaded, String? error) {
    if (!hasLoaded && isLoading) return false;
    if (products.isNotEmpty) return true;
    if (hasLoaded) return true;
    if (error != null) return true;
    return false;
  }
}

class _PromoBanner extends StatelessWidget {
  const _PromoBanner({required this.banner, required this.onTap});

  final BannerModel banner;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final gambar = banner.gambar?.trim();
    if (gambar == null || gambar.isEmpty) {
      return const SizedBox.shrink();
    }

    return Material(
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 2,
          child: ProductImage(
            url: gambar,
            fit: BoxFit.cover,
            cacheWidth: 1200,
            width: double.infinity,
            height: double.infinity,
          ),
        ),
      ),
    );
  }
}

class _CategoryItem extends StatelessWidget {
  const _CategoryItem({required this.category, required this.onTap});

  final category_model.ProductCategory category;
  final VoidCallback onTap;

  static IconData iconFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('sayur')) return Icons.eco_rounded;
    if (n.contains('buah')) return Icons.local_florist_rounded;
    if (n.contains('bibit') || n.contains('benih')) return Icons.spa_rounded;
    if (n.contains('pupuk')) return Icons.grass_rounded;
    if (n.contains('alat')) return Icons.agriculture_rounded;
    if (n.contains('pangan') || n.contains('sembako') || n.contains('harian')) {
      return Icons.rice_bowl_rounded;
    }
    return Icons.category_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final icon = iconFor(category.nama);
    final gambar = category.gambar?.trim();

    return SizedBox(
      width: 72,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: p.brandSoft,
                shape: BoxShape.circle,
                border: Border.all(color: p.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: gambar == null || gambar.isEmpty
                  ? Icon(icon, color: p.brandText, size: 26)
                  : ProductImage(
                      url: gambar,
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                      width: 56,
                      height: 56,
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              category.nama,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

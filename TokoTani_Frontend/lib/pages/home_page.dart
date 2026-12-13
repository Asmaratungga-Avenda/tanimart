import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/cart_actions.dart';
import '../core/utils/formatters.dart';
import '../core/utils/ui.dart';
import '../models/category.dart' as category_model;
import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/product_provider.dart';
import '../widgets/app_logo.dart';
import '../widgets/app_search_field.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/motion/spring_press.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../widgets/product_card.dart';
import '../widgets/product_image.dart';
import '../widgets/section_header.dart';
import '../widgets/skeleton.dart';
import '../widgets/state_views.dart';
import 'product_detail_page.dart';

/// Beranda: sapaan, pencarian, banner toko, kategori, pilihan produk, dan
/// katalog ringkas. Setiap bagian memakai komposisi berbeda agar halaman
/// tidak terasa seperti tumpukan kartu yang sama.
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

  void _open(Product product, {Object? heroTag}) {
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => ProductDetailPage(
          productId: product.id,
          initialProduct: product,
          heroTag: heroTag,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = context.select<ProductProvider, List<Product>>(
      (p) => p.all,
    );
    final categories = context
        .select<ProductProvider, List<category_model.ProductCategory>>(
          (p) => p.categories,
        );
    final isLoading = context.select<ProductProvider, bool>((p) => p.isLoading);
    final hasLoaded = context.select<ProductProvider, bool>((p) => p.hasLoaded);
    final error = context.select<ProductProvider, String?>(
      (p) => p.errorMessage,
    );
    final isOffline = context.select<ProductProvider, bool>((p) => p.isOffline);
    final firstName = context.select<AuthProvider, String>((a) => a.firstName);
    final displayName = context.select<AuthProvider, String>(
      (a) => a.displayName,
    );
    final cart = context.watch<CartProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    final latest = products.where((e) => e.isAvailable).toList()
      ..sort((a, b) => b.id.compareTo(a.id));
    final latestRow = latest.take(6).toList();
    final budgetRow = latest.toList()
      ..sort((a, b) => a.harga.compareTo(b.harga));
    final budget = budgetRow.take(3).toList();
    final gridProducts = products.take(8).toList();

    final loaded = _hasLoaded(products, isLoading, hasLoaded, error);
    final initial = displayName.isEmpty
        ? '?'
        : displayName.characters.first.toUpperCase();

    final List<Widget> content = [];

    if (!loaded) {
      content.add(
        const SliverToBoxAdapter(
          child: ProductGridSkeleton(
            padding: EdgeInsets.fromLTRB(20, 15, 20, 24),
            itemCount: 4,
          ),
        ),
      );
    } else if (products.isEmpty && error != null) {
      content.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxl),
            child: ErrorView(
              message: error,
              scrollable: false,
              onRetry: () => context.read<ProductProvider>().refresh(),
            ),
          ),
        ),
      );
    } else if (products.isEmpty && hasLoaded) {
      content.add(
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.xxl),
            child: EmptyView(
              icon: Icons.storefront_outlined,
              title: 'Belum ada produk',
              message:
                  'Produk akan tampil di sini setelah ditambahkan oleh toko.',
              scrollable: false,
            ),
          ),
        ),
      );
    } else {
      if (latestRow.isNotEmpty) {
        content.add(
          SliverToBoxAdapter(
            child: SectionHeader(
              eyebrow: 'Baru masuk',
              title: 'Pilihan hari ini',
              onAction: () => _openCatalog(),
            ),
          ),
        );
        content.add(
          SliverToBoxAdapter(
            child: SizedBox(
              height: 194,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: AppSpacing.page,
                itemCount: latestRow.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final product = latestRow[index];
                  final tag = 'home-rail-${product.id}';
                  return StaggeredEntrance(
                    key: ValueKey<int>(product.id),
                    index: index,
                    playKey: tag,
                    child: _RailCard(
                      product: product,
                      heroTag: tag,
                      onTap: () => _open(product, heroTag: tag),
                    ),
                  );
                },
              ),
            ),
          ),
        );
      }

      content.add(
        SliverToBoxAdapter(
          child: StaggeredEntrance(
            playKey: 'home-harvest',
            child: _HarvestBand(onTap: () => _openCatalog()),
          ),
        ),
      );

      if (budget.isNotEmpty) {
        content.add(
          SliverToBoxAdapter(
            child: SectionHeader(
              eyebrow: 'Lebih hemat',
              title: 'Ramah kantong',
              actionLabel: 'Urutkan harga',
              onAction: () {
                context.read<ProductProvider>().setSort(ProductSort.priceAsc);
                _openCatalog();
              },
            ),
          ),
        );
        content.add(
          SliverToBoxAdapter(
            child: Padding(
              padding: AppSpacing.page,
              child: _BudgetList(
                products: budget,
                isAdding: cart.isAdding,
                onOpen: (product, tag) => _open(product, heroTag: tag),
                onAdd: (product) => addProductToCart(context, product),
              ),
            ),
          ),
        );
      }

      content.add(
        SliverToBoxAdapter(
          child: SectionHeader(
            eyebrow: 'Katalog',
            title: 'Semua produk',
            onAction: () => _openCatalog(),
          ),
        ),
      );
      content.add(
        SliverPadding(
          padding: AppSpacing.scrollBottom,
          sliver: SliverProductGrid(
            products: gridProducts,
            heroPrefix: 'home-grid',
            staggerPrefix: 'home-grid',
            onOpen: (product) =>
                _open(product, heroTag: 'home-grid-${product.id}'),
            onAdd: (product) => addProductToCart(context, product),
            isAdding: cart.isAdding,
          ),
        ),
      );
    }

    final offlineBanner = isOffline
        ? SliverToBoxAdapter(
            child: Container(
              color: p.warningSoft,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Icon(Icons.wifi_off_rounded, size: 16, color: p.warning),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Mode offline — menampilkan data tersimpan terakhir',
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
                child: StaggeredEntrance(
                  playKey: 'home-top',
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const AppLogo(size: 30),
                            const Spacer(),
                            Semantics(
                              button: true,
                              label: 'Buka akun',
                              child: SpringPress(
                                scale: 0.92,
                                child: Material(
                                  color: p.brandSoft,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    onTap: () => context
                                        .read<NavigationProvider>()
                                        .select(AppTab.account),
                                    customBorder: const CircleBorder(),
                                    child: SizedBox(
                                      width: 40,
                                      height: 40,
                                      child: Center(
                                        child: Text(
                                          initial,
                                          style: text.titleSmall?.copyWith(
                                            color: p.brandText,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          'Halo, $firstName',
                          style: text.bodySmall?.copyWith(color: p.textMuted),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Hasil panen segar\nuntuk dapur hari ini',
                          style: text.headlineMedium,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AppSearchField(
                          controller: _search,
                          hint: 'Cari sayur, buah, atau kebutuhan dapur',
                          onSubmitted: (value) =>
                              _openCatalog(query: value.trim()),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: StaggeredEntrance(
                  index: 1,
                  playKey: 'home-banner',
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: BannerCarousel(onTap: () => _openCatalog()),
                  ),
                ),
              ),
              if (categories.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHeader(
                    eyebrow: 'Jelajahi',
                    title: 'Kategori',
                    actionLabel: 'Semua',
                    onAction: () => _openCatalog(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 100,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: AppSpacing.page,
                      itemCount: categories.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: AppSpacing.md),
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        final key = 'home-cat-${category.nama}';
                        return StaggeredEntrance(
                          key: ValueKey<String>(key),
                          index: index,
                          playKey: key,
                          child: _CategoryItem(
                            category: category,
                            onTap: () => _openCatalog(category: category.nama),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 6)),
              ],
              ...content,
            ],
          ),
        ),
      ),
    );
  }

  bool _hasLoaded(
    List<Product> products,
    bool isLoading,
    bool hasLoaded,
    String? error,
  ) {
    if (!hasLoaded && isLoading) return false;
    if (products.isNotEmpty) return true;
    if (hasLoaded) return true;
    if (error != null) return true;
    return false;
  }
}

/// Kartu editorial untuk rel produk: foto besar, nama, dan harga tanpa
/// kotak pembungkus agar berbeda dari grid katalog.
class _RailCard extends StatelessWidget {
  const _RailCard({
    required this.product,
    required this.heroTag,
    required this.onTap,
  });

  final Product product;
  final Object heroTag;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return SizedBox(
      width: 168,
      child: SpringPress(
        scale: 0.97,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: SizedBox(
                  width: 168,
                  height: 120,
                  child: ProductImage(
                    url: product.foto,
                    cacheWidth: 420,
                    fit: BoxFit.cover,
                    heroTag: heroTag,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              Text(
                product.kategori,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelSmall?.copyWith(color: p.textMuted),
              ),
              const SizedBox(height: 2),
              Text(
                product.nama,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleSmall,
              ),
              const SizedBox(height: 2),
              Text(
                '${formatRupiah(product.harga)} · ${product.satuanJual}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: p.brandText,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Daftar harga terjangkau dalam satu permukaan, bukan tiga kartu terpisah.
class _BudgetList extends StatelessWidget {
  const _BudgetList({
    required this.products,
    required this.isAdding,
    required this.onOpen,
    required this.onAdd,
  });

  final List<Product> products;
  final bool Function(int productId) isAdding;

  /// Menerima tag Hero yang sudah dinamai per sumber.
  final void Function(Product product, String heroTag) onOpen;
  final ValueChanged<Product> onAdd;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < products.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 80),
            StaggeredEntrance(
              index: i,
              playKey: 'home-budget-${products[i].id}',
              child: InkWell(
                onTap: () =>
                    onOpen(products[i], 'home-budget-${products[i].id}'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: ProductImage(
                          url: products[i].foto,
                          cacheWidth: 180,
                          borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                          heroTag: 'home-budget-${products[i].id}',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              products[i].nama,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatRupiah(products[i].harga)} / ${products[i].satuanJual}',
                              style: text.bodySmall?.copyWith(
                                color: p.brandText,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      SpringPress(
                        scale: 0.9,
                        enabled: !isAdding(products[i].id),
                        child: Semantics(
                          button: true,
                          label: 'Tambah ${products[i].nama} ke keranjang',
                          child: Material(
                            color: p.sunken,
                            borderRadius: BorderRadius.circular(
                              AppRadius.sm + 2,
                            ),
                            child: InkWell(
                              onTap: isAdding(products[i].id)
                                  ? null
                                  : () => onAdd(products[i]),
                              borderRadius: BorderRadius.circular(
                                AppRadius.sm + 2,
                              ),
                              child: SizedBox(
                                width: 36,
                                height: 36,
                                child: Center(
                                  child: isAdding(products[i].id)
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: p.brandText,
                                          ),
                                        )
                                      : Icon(
                                          Icons.add_rounded,
                                          size: AppIconSize.md,
                                          color: p.brandText,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Pita informasi asal pengiriman. Warna hijau dipakai sebagai satu momen
/// warna di halaman; tidak ada klaim promo yang tidak tersedia di sistem.
class _HarvestBand extends StatelessWidget {
  const _HarvestBand({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
      child: SpringPress(
        scale: 0.985,
        child: Material(
          color: p.beige,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 14,
                              height: 3,
                              decoration: BoxDecoration(
                                color: p.accent,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'Dari gudang Malang',
                              style: text.labelSmall?.copyWith(
                                color: p.accentText,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs + 2),
                        Text(
                          'Dikirim dari Tanjungrejo ke alamatmu',
                          style: text.titleMedium?.copyWith(
                            color: p.textPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Ongkir dihitung dari lokasi pengiriman saat checkout',
                          style: text.bodySmall?.copyWith(
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Icon(
                    Icons.local_shipping_outlined,
                    size: 34,
                    color: p.accentText,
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
    final image = category.gambar;

    return SizedBox(
      width: 76,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: p.sunken,
                borderRadius: BorderRadius.circular(AppRadius.md + 2),
                border: Border.all(color: p.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: image == null || image.trim().isEmpty
                  ? Icon(icon, color: p.brandText, size: AppIconSize.lg)
                  : ProductImage(
                      url: image,
                      cacheWidth: 180,
                      fit: BoxFit.cover,
                    ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              category.nama,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: p.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

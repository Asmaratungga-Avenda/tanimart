import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/config/api_config.dart';
import '../core/navigation/app_route.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/cart_actions.dart';
import '../core/utils/category_icon.dart';
import '../core/utils/formatters.dart';
import '../core/utils/ui.dart';
import '../models/category.dart' as category_model;
import '../models/product.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/product_provider.dart';
import '../widgets/app/app_logo.dart';
import '../widgets/app/app_search_field.dart';
import '../widgets/banners/banner_carousel.dart';
import '../widgets/product/category_tile.dart';
import '../widgets/motion/spring_press.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../widgets/product/product_card.dart';
import '../widgets/product/product_image.dart';
import '../helpers/product_asset_helper.dart';
import '../widgets/app/section_header.dart';
import '../widgets/status/skeleton.dart';
import '../widgets/status/state_views.dart';
import 'product_detail_page.dart';
import 'notification_page.dart';

/// Beranda: sapaan, pencarian, kategori, banner promo, pilihan hari ini, dan
/// katalog ringkas. Komponen yang dipakai di sini (ubin kategori, kartu
/// produk, banner, judul bagian) menjadi standar untuk halaman lain.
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

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 11) return 'Selamat Pagi!';
    if (hour < 15) return 'Selamat Siang!';
    if (hour < 18) return 'Selamat Sore!';
    return 'Selamat Malam!';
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
    final selectedCategory = context.select<ProductProvider, String?>(
      (p) => p.category,
    );
    final isLoading = context.select<ProductProvider, bool>((p) => p.isLoading);
    final hasLoaded = context.select<ProductProvider, bool>((p) => p.hasLoaded);
    final error = context.select<ProductProvider, String?>(
      (p) => p.errorMessage,
    );
    final isOffline = context.select<ProductProvider, bool>((p) => p.isOffline);
    final displayName = context.select<AuthProvider, String>(
      (a) => a.displayName,
    );
    final avatarUrl = context.select<AuthProvider, String?>(
      (a) => a.avatarUrl,
    );
    final cartCount = context.select<CartProvider, int>(
      (cart) => cart.badgeCount,
    );
    final notifications = context.watch<NotificationProvider>();
    final p = context.palette;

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
            padding: EdgeInsets.fromLTRB(20, 18, 20, 24),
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
              title: 'Pilihan Hari Ini',
              onAction: () => _openCatalog(),
            ),
          ),
        );
        content.add(
          SliverToBoxAdapter(
            child: SizedBox(
              height: ProductRailCard.height + 4,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: AppSpacing.page,
                clipBehavior: Clip.none,
                itemCount: latestRow.length,
                separatorBuilder: (_, _) => const SizedBox(width: 14),
                itemBuilder: (context, index) {
                  final product = latestRow[index];
                  final tag = 'home-rail-${product.id}';
                  return Selector<CartProvider, bool>(
                    selector: (_, cart) => cart.isAdding(product.id),
                    builder: (context, adding, _) => StaggeredEntrance(
                      key: ValueKey<int>(product.id),
                      index: index,
                      playKey: tag,
                      child: ProductRailCard(
                        product: product,
                        heroTag: tag,
                        adding: adding,
                        onTap: () => _open(product, heroTag: tag),
                        onAdd: () => addProductToCart(context, product),
                      ),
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
            playKey: 'home-shipping',
            child: _ShippingBand(onTap: () => _openCatalog()),
          ),
        ),
      );

      if (budget.isNotEmpty) {
        content.add(
          SliverToBoxAdapter(
            child: SectionHeader(
              eyebrow: 'Lebih hemat',
              title: 'Ramah Kantong',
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
            title: 'Semua Produk',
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
          ),
        ),
      );
    }

    final offlineBanner = isOffline
        ? SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Container(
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
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Mode offline — menampilkan data tersimpan terakhir',
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: p.warning),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        : const SliverToBoxAdapter(child: SizedBox.shrink());

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          color: p.brand,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              offlineBanner,
              SliverToBoxAdapter(
                child: StaggeredEntrance(
                  playKey: 'home-top',
                  child: _HomeHeader(
                    greeting: _greeting,
                    name: displayName.isEmpty
                        ? 'Sahabat TaniMart'
                        : displayName,
                    initial: initial,
                    avatarUrl: ApiConfig.resolveMedia(avatarUrl),
                    cartCount: cartCount,
                    notificationCount: notifications.unreadCount,
                    search: _search,
                    onCart: () =>
                        context.read<NavigationProvider>().select(AppTab.cart),
                    onAccount: () => context.read<NavigationProvider>().select(
                      AppTab.account,
                    ),
                    onSearch: (value) => _openCatalog(query: value.trim()),
                    onSort: (sort) {
                      context.read<ProductProvider>().setSort(sort);
                      _openCatalog();
                    },
                  ),
                ),
              ),
              if (categories.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: SectionHeader(
                    title: 'Kategori',
                    actionLabel: 'Semua',
                    onAction: () => _openCatalog(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 110,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: AppSpacing.page,
                      itemCount: categories.length + 1,
                      separatorBuilder: (_, _) =>
                          const SizedBox(width: AppSpacing.sm),
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return StaggeredEntrance(
                            playKey: 'home-cat-all',
                            child: CategoryTile(
                              label: 'Semua',
                              icon: Icons.grid_view_rounded,
                              selected: selectedCategory == null,
                              onTap: () => _openCatalog(),
                            ),
                          );
                        }
                        final category = categories[index - 1];
                        final key = 'home-cat-${category.nama}';
                        return StaggeredEntrance(
                          key: ValueKey<String>(key),
                          index: index,
                          playKey: key,
                          child: CategoryTile(
                            label: category.nama,
                            icon: categoryIcon(category.nama),
                            imageAsset: categoryAsset(category.nama),
                            selected:
                                selectedCategory?.toLowerCase() ==
                                category.nama.toLowerCase(),
                            onTap: () => _openCatalog(category: category.nama),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
              SliverToBoxAdapter(
                child: StaggeredEntrance(
                  index: 1,
                  playKey: 'home-counter',
                  child: _CounterBar(
                    totalProduk: products.where((p) => p.isAvailable).length,
                    cartCount: cartCount,
                    totalKategori: categories.length,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: StaggeredEntrance(
                  index: 1,
                  playKey: 'home-banner',
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: BannerCarousel(onTap: () => _openCatalog()),
                  ),
                ),
              ),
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

/// Kepala beranda: logo, aksi cepat, sapaan, dan pencarian. Dua lingkaran
/// lembut di belakang memberi latar organik tanpa mengganggu keterbacaan.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.greeting,
    required this.name,
    required this.initial,
    required this.avatarUrl,
    required this.cartCount,
    required this.notificationCount,
    required this.search,
    required this.onCart,
    required this.onAccount,
    required this.onSearch,
    required this.onSort,
  });

  final String greeting;
  final String name;
  final String initial;
  final String? avatarUrl;
  final int cartCount;
  final int notificationCount;
  final TextEditingController search;
  final VoidCallback onCart;
  final VoidCallback onAccount;
  final ValueChanged<String> onSearch;
  final ValueChanged<ProductSort> onSort;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Stack(
      children: [
        Positioned(
          top: -110,
          right: -70,
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(color: p.beige, shape: BoxShape.circle),
          ),
        ),
        Positioned(
          top: 44,
          right: -34,
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: p.accentSoft,
              shape: BoxShape.circle,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Flexible(child: AppLogo(size: 34)),
                  const Spacer(),
                  _HeaderIconButton(
                    icon: Icons.shopping_bag_outlined,
                    tooltip: 'Buka keranjang',
                    badge: cartCount,
                    onTap: onCart,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _HeaderIconButton(
                    icon: Icons.notifications_outlined,
                    tooltip: 'Notifikasi',
                    badge: notificationCount,
                    onTap: () => Navigator.of(context).push(
                      AppRoute<void>(builder: (_) => const NotificationPage()),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SpringPress(
                    scale: 0.92,
                    child: Semantics(
                      button: true,
                      label: 'Buka akun',
                      child: Material(
                        color: p.brand,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onAccount,
                          customBorder: const CircleBorder(),
                          child: SizedBox(
                            key: const Key('home-account-avatar'),
                            width: 42,
                            height: 42,
                            child: avatarUrl != null && avatarUrl!.isNotEmpty
                                ? ProductImage(
                                    url: avatarUrl,
                                    width: 42,
                                    height: 42,
                                    cacheWidth: 128,
                                    fit: BoxFit.cover,
                                    fallback: Center(
                                      child: Text(
                                        initial,
                                        style: text.titleSmall?.copyWith(
                                          color: p.onBrand,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                : Center(
                                    child: Text(
                                      initial,
                                      style: text.titleSmall?.copyWith(
                                        color: p.onBrand,
                                        fontWeight: FontWeight.w700,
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
                '$greeting 👋',
                style: text.bodyLarge?.copyWith(
                  color: p.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.headlineMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Belanja hasil pertanian segar,\nlebih mudah di TaniMart 🌱',
                style: text.bodyMedium?.copyWith(
                  color: p.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppSearchField(
                controller: search,
                onSubmitted: onSearch,
                trailing: PopupMenuButton<ProductSort>(
                  tooltip: 'Urutkan produk',
                  icon: Icon(
                    Icons.tune_rounded,
                    size: AppIconSize.md,
                    color: p.brandText,
                  ),
                  onSelected: onSort,
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: ProductSort.none,
                      child: Text('Bawaan'),
                    ),
                    PopupMenuItem(
                      value: ProductSort.priceAsc,
                      child: Text('Harga terendah'),
                    ),
                    PopupMenuItem(
                      value: ProductSort.priceDesc,
                      child: Text('Harga tertinggi'),
                    ),
                    PopupMenuItem(
                      value: ProductSort.name,
                      child: Text('Nama A-Z'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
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
    return SpringPress(
      scale: 0.92,
      child: Semantics(
        button: true,
        label: badge > 0 ? '$tooltip, $badge produk' : tooltip,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Material(
                color: p.card,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: onTap,
                  customBorder: const CircleBorder(),
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(icon, size: 22, color: p.textPrimary),
                  ),
                ),
              ),
              if (badge > 0)
                Positioned(
                  top: -2,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    constraints: const BoxConstraints(
                      minWidth: 19,
                      minHeight: 19,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.error,
                      borderRadius: BorderRadius.circular(9.5),
                      border: Border.all(color: p.background, width: 1.5),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      style: TextStyle(
                        color: scheme.onError,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        fontFeatures: const [FontFeature.tabularFigures()],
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

/// Daftar harga terjangkau dalam satu permukaan, bukan tiga kartu terpisah.
class _BudgetList extends StatelessWidget {
  const _BudgetList({
    required this.products,
    required this.onOpen,
    required this.onAdd,
  });

  final List<Product> products;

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
            if (i > 0) Divider(height: 1, indent: 82, color: p.border),
            StaggeredEntrance(
              index: i,
              playKey: 'home-budget-${products[i].id}',
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.lg),
                onTap: () =>
                    onOpen(products[i], 'home-budget-${products[i].id}'),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                        child: SizedBox(
                          width: 58,
                          height: 58,
                          child: ColoredBox(
                            color: p.sunken,
                            child: ProductAssetHelper.buildImage(
                              nama: products[i].nama,
                              kategori: products[i].kategori,
                              imagePath: products[i].imagePath,
                              cacheWidth: 400,
                            ),
                          ),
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
                      Selector<CartProvider, bool>(
                        selector: (_, cart) => cart.isAdding(products[i].id),
                        builder: (_, adding, _) => AddToCartButton(
                          enabled: products[i].isAvailable,
                          loading: adding,
                          onTap: () => onAdd(products[i]),
                          size: 34,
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

/// Pita informasi pengiriman: asal gudang dan dasar perhitungan ongkir.
class _ShippingBand extends StatelessWidget {
  const _ShippingBand({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
      child: SpringPress(
        scale: 0.99,
        child: Material(
          color: p.beige,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                Positioned(
                  right: -26,
                  bottom: -34,
                  child: Icon(
                    Icons.eco_rounded,
                    size: 96,
                    color: p.brand.withValues(alpha: 0.08),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: p.card,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Icon(
                          Icons.local_shipping_rounded,
                          size: 24,
                          color: p.brandText,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Dikirim dari Tanjungrejo, Malang',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Ongkir dihitung sesuai alamat tujuan saat checkout',
                              maxLines: 2,
                              style: text.bodySmall?.copyWith(
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: p.card,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 18,
                          color: p.brandText,
                        ),
                      ),
                    ],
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

/// Bar penghitung ringan di Beranda: total produk tersedia, jumlah item
/// keranjang, dan jumlah kategori. Data diambil dari state in-memory/cache
/// tanpa request API tambahan (PRD Second Section 4.1).
class _CounterBar extends StatelessWidget {
  const _CounterBar({
    required this.totalProduk,
    required this.cartCount,
    required this.totalKategori,
  });

  final int totalProduk;
  final int cartCount;
  final int totalKategori;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(
        children: [
          _CounterItem(
            label: 'Produk Tersedia',
            value: totalProduk.toString(),
            icon: Icons.inventory_2_outlined,
            color: p.brand,
          ),
          const SizedBox(width: AppSpacing.sm),
          _CounterItem(
            label: 'Di Keranjang',
            value: cartCount.toString(),
            icon: Icons.shopping_bag_outlined,
            color: p.warning,
          ),
          const SizedBox(width: AppSpacing.sm),
          _CounterItem(
            label: 'Kategori',
            value: totalKategori.toString(),
            icon: Icons.category_outlined,
            color: p.accent,
          ),
        ],
      ),
    );
  }
}

class _CounterItem extends StatelessWidget {
  const _CounterItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    style: text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  Text(
                    label,
                    style: text.bodySmall?.copyWith(color: p.textSecondary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/ui.dart';
import '../providers/address_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/app_logo.dart';
import '../widgets/motion/spring_press.dart';
import '../widgets/motion/staggered_entrance.dart';
import 'address_book_page.dart';

/// Akun: identitas pelanggan, alamat pengiriman, pintasan pesanan, pilihan
/// tema, dan keluar.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AddressProvider>().loadIfNeeded();
    });
  }

  Future<void> _logout(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final nav = context.read<NavigationProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmDialog(
      context,
      title: 'Keluar dari akun?',
      message: 'Anda perlu masuk lagi untuk berbelanja.',
      confirmLabel: 'Keluar',
      destructive: true,
    );
    if (!ok) return;
    final revoked = await auth.signOut();
    nav.reset();
    if (!revoked) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Anda sudah keluar di perangkat ini, tetapi server belum dapat dihubungi.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final addressProvider = context.watch<AddressProvider>();
    final defaultAddress = addressProvider.defaultAddress;
    final addressLabel = defaultAddress?.label?.trim() ?? '';
    final addressSubtitle = defaultAddress == null
        ? (addressProvider.isLoading
              ? 'Memuat alamat...'
              : 'Atur alamat utama untuk checkout')
        : '${addressLabel.isEmpty ? '' : '$addressLabel · '}${defaultAddress.address}';
    final themeMode = context.select<ThemeProvider, ThemeMode>((t) => t.mode);
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final name = auth.displayName;
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.xxxl,
          ),
          children: [
            Row(
              children: [
                const AppLogo(size: 30),
                const Spacer(),
                Text(
                  'Akun',
                  style: text.labelMedium?.copyWith(color: p.textMuted),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            StaggeredEntrance(
              playKey: 'profile-header',
              child: Row(
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color: p.brand,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initial,
                      style: text.headlineSmall?.copyWith(
                        color: p.onBrand,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.headlineSmall?.copyWith(fontSize: 22),
                        ),
                        if (auth.email.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            auth.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodySmall?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: BrandColors.lime,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Aktivitas',
                  style: text.labelMedium?.copyWith(
                    color: p.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            StaggeredEntrance(
              index: 1,
              playKey: 'profile-activity',
              child: AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _MenuTile(
                      icon: Icons.receipt_long_outlined,
                      title: 'Pesanan Saya',
                      subtitle: 'Riwayat dan status pengiriman',
                      onTap: () => context.read<NavigationProvider>().select(
                        AppTab.orders,
                      ),
                    ),
                    Divider(height: 1, indent: 60, color: p.border),
                    _MenuTile(
                      icon: Icons.location_on_outlined,
                      title: 'Alamat Pengiriman',
                      subtitle: addressSubtitle,
                      onTap: () => Navigator.of(context).push(
                        AppRoute<void>(
                          builder: (_) => const AddressBookPage(),
                        ),
                      ),
                    ),
                    Divider(height: 1, indent: 60, color: p.border),
                    _MenuTile(
                      icon: Icons.shopping_bag_outlined,
                      title: 'Keranjang',
                      subtitle: 'Lanjutkan belanja yang tersimpan',
                      onTap: () => context.read<NavigationProvider>().select(
                        AppTab.cart,
                      ),
                    ),
                    Divider(height: 1, indent: 60, color: p.border),
                    _MenuTile(
                      icon: Icons.storefront_outlined,
                      title: 'Jelajahi Produk',
                      subtitle: 'Lihat hasil panen terbaru',
                      onTap: () => context.read<NavigationProvider>().select(
                        AppTab.products,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: BrandColors.lime,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Tampilan',
                  style: text.labelMedium?.copyWith(
                    color: p.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            StaggeredEntrance(
              index: 2,
              playKey: 'profile-theme',
              child: AppCard(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mode warna aplikasi', style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      'Ikuti sistem atau pilih sendiri.',
                      style: text.bodySmall?.copyWith(color: p.textMuted),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    SpringPress(
                      scale: 0.985,
                      child: SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            selectedBackgroundColor: p.brandSoft,
                            selectedForegroundColor: p.brandText,
                            foregroundColor: p.textSecondary,
                            side: BorderSide(color: p.border),
                          ),
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('Terang'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('Gelap'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('Sistem'),
                            ),
                          ],
                          selected: {themeMode},
                          onSelectionChanged: (selection) => context
                              .read<ThemeProvider>()
                              .setMode(selection.first),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            SpringPress(
              scale: 0.985,
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _logout(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.danger,
                    side: BorderSide(color: p.dangerSoft),
                    backgroundColor: p.dangerSoft,
                  ),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Keluar dari akun'),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Center(
              child: Text(
                'TaniMart · hasil panen lokal',
                style: text.labelSmall?.copyWith(color: p.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return SpringPress(
      scale: 0.985,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, size: AppIconSize.md, color: p.brandText),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: p.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

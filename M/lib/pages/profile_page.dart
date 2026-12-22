import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/config/api_config.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/ui.dart';
import '../models/photo_upload.dart';
import '../providers/auth_provider.dart';
import '../providers/navigation_provider.dart';
import '../providers/theme_provider.dart';
import '../services/photo_service.dart';
import '../widgets/app/app_card.dart';
import '../widgets/app/app_logo.dart';
import '../widgets/motion/spring_press.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../widgets/photo_feedback.dart';
import '../widgets/product/product_image.dart';

/// Akun: identitas pelanggan, foto profil, pintasan pesanan, tema, dan keluar.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.photoSelector});

  final PhotoSelector? photoSelector;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  bool _pickingAvatar = false;

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    if (auth.isAvatarBusy) return;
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

  Future<void> _pickAvatar() async {
    final auth = context.read<AuthProvider>();
    if (_pickingAvatar || auth.isAvatarBusy) return;
    final selector = widget.photoSelector ?? context.read<PhotoSelector>();
    _pickingAvatar = true;
    try {
      final source = await showPhotoSourceSheet(
        context,
        title: 'Perbarui Foto Profil',
      );
      if (!mounted || source == null) return;

      List<PhotoUpload> photos;
      try {
        photos = await selector.pickAndPrepare(source, limit: 1);
      } on PhotoException catch (error) {
        if (mounted) await showPhotoException(context, error);
        return;
      } catch (_) {
        if (mounted) {
          await showPhotoException(
            context,
            const PhotoException(
              PhotoErrorKind.unknown,
              'Foto profil belum dapat dipilih. Silakan coba lagi.',
            ),
          );
        }
        return;
      }
      if (!mounted || photos.isEmpty) return;

      final confirmed = await showPhotoPreviewDialog(
        context,
        photos: photos,
        title: 'Pratinjau Foto Profil',
        confirmLabel: 'Simpan Foto',
      );
      if (!mounted || !confirmed) return;

      final error = await auth.updateAvatar(photos.first);
      if (!mounted) return;
      if (error != null) {
        showAppSnack(context, error, error: true);
      } else {
        showAppSnack(context, 'Foto profil berhasil diperbarui.');
      }
    } finally {
      _pickingAvatar = false;
    }
  }

  Future<void> _removeAvatar(AuthProvider auth) async {
    if (_pickingAvatar || auth.isAvatarBusy) return;
    final ok = await confirmDialog(
      context,
      title: 'Hapus foto profil?',
      message: 'Foto profil akan dihapus dan diganti dengan inisial nama Anda.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await auth.deleteAvatar();
    if (!mounted) return;
    if (error != null) {
      showAppSnack(context, error, error: true);
    } else {
      showAppSnack(context, 'Foto profil berhasil dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final themeMode = context.select<ThemeProvider, ThemeMode>((t) => t.mode);
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final name = auth.displayName;
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final hasAvatar = auth.avatarUrl != null;
    final resolvedAvatar = ApiConfig.resolveMedia(auth.avatarUrl);
    final avatarBusy = auth.isAvatarBusy;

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
            const SizedBox(height: AppSpacing.xxl),
            StaggeredEntrance(
              playKey: 'profile-header',
              child: Row(
                children: [
                  Semantics(
                    button: true,
                    enabled: !avatarBusy,
                    label: hasAvatar
                        ? 'Ganti foto profil'
                        : 'Tambah foto profil',
                    child: Material(
                      type: MaterialType.transparency,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: avatarBusy ? null : _pickAvatar,
                        child: SizedBox(
                          width: 74,
                          height: 74,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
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
                              ClipOval(
                                child: ProductImage(
                                  url: resolvedAvatar,
                                  cacheWidth: 220,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                              if (avatarBusy)
                                Positioned.fill(
                                  child: ClipOval(
                                    child: ColoredBox(
                                      color: p.surface.withValues(alpha: 0.68),
                                      child: Center(
                                        child: SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.2,
                                            color: p.brandText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: p.brand,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: p.surface,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.photo_camera_outlined,
                                    size: 14,
                                    color: p.onBrand,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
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
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                OutlinedButton.icon(
                  key: const Key('profile-avatar-edit'),
                  onPressed: avatarBusy ? null : _pickAvatar,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.photo_camera_outlined, size: 17),
                  label: Text(hasAvatar ? 'Ganti Foto' : 'Tambah Foto Profil'),
                ),
                if (hasAvatar)
                  OutlinedButton.icon(
                    key: const Key('profile-avatar-delete'),
                    onPressed: avatarBusy ? null : () => _removeAvatar(auth),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      foregroundColor: p.danger,
                      backgroundColor: p.dangerSoft,
                      side: BorderSide(color: p.dangerSoft),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Hapus Foto'),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxl),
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
            const SizedBox(height: AppSpacing.xxl),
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
                  onPressed: auth.isAvatarBusy ? null : () => _logout(),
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
            vertical: AppSpacing.md,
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

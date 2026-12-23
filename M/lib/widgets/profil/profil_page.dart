import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/api_config.dart';
import '../../core/navigation/app_route.dart';
import '../../core/utils/ui.dart';
import '../../models/location_selection.dart';
import '../../models/photo_upload.dart';
import '../../pages/location_picker_page.dart';
import '../../providers/auth_provider.dart';
import '../../providers/navigation_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/api_service.dart';
import '../../services/photo_service.dart';
import '../photo_crop_dialog.dart';
import '../photo_feedback.dart';
import '../product/product_image.dart';

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key, this.photoSelector});

  final PhotoSelector? photoSelector;

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  final _nameController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _emailController = TextEditingController();

  bool _pickingAvatar = false;
  DateTime? _lastLogin;
  bool _initialized = false;

  List<Map<String, dynamic>> _savedAddresses = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final auth = context.read<AuthProvider>();
      final name = auth.displayName.isNotEmpty
          ? auth.displayName
          : 'Pelanggan TaniMart';
      _nameController.text = name;
      _nicknameController.text = name.replaceAll(' ', '');
      _emailController.text = auth.email.isNotEmpty
          ? auth.email
          : 'User@tokotani.com';
      _lastLogin = DateTime.now();
      _initialized = true;
      _loadAddresses();
    }
  }

  Future<void> _loadAddresses() async {
    try {
      final list = await ApiService.getAddresses();
      if (mounted) setState(() => _savedAddresses = list);
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  String _deviceName() {
    if (kIsWeb) return 'Web Browser';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'Android';
      case TargetPlatform.iOS:
        return 'iOS';
      case TargetPlatform.windows:
        return 'Windows';
      case TargetPlatform.macOS:
        return 'macOS';
      case TargetPlatform.linux:
        return 'Linux';
      case TargetPlatform.fuchsia:
        return 'Fuchsia';
    }
  }

  String _formatLastLogin() {
    if (_lastLogin == null) return 'Belum tercatat';
    final dt = _lastLogin!;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '${dt.day}/${dt.month}/${dt.year} $hh:$mm';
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

      final cropped = await showAvatarCropDialog(context, photo: photos.first);
      if (!mounted || cropped == null) return;

      final error = await auth.updateAvatar(cropped);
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

  void _showAvatarCrudSheet() {
    final auth = context.read<AuthProvider>();
    if (auth.isAvatarBusy) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih / Ubah Foto Profil'),
              onTap: () {
                Navigator.pop(ctx);
                _pickAvatar();
              },
            ),
            if (auth.avatarUrl != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  'Hapus Foto Profil',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeAvatar(auth);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _saveIdentity() {
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Perubahan identitas berhasil disimpan')),
    );
  }

  void _showAddressCrudDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text('Alamat Tersimpan'),
              content: SizedBox(
                width: double.maxFinite,
                child: _savedAddresses.isEmpty
                    ? const Text('Belum ada alamat tersimpan.')
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: _savedAddresses.length,
                        separatorBuilder: (_, _) => const Divider(height: 12),
                        itemBuilder: (_, i) {
                          final item = _savedAddresses[i];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(item['label']?.toString() ?? ''),
                            subtitle: Text(item['alamat']?.toString() ?? ''),
                            trailing: IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                              onPressed: () async {
                                final id = int.tryParse('${item['id']}');
                                if (id != null) {
                                  try {
                                    await ApiService.deleteAddress(id);
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                'Gagal menghapus alamat: $e',
                                              ),
                                            ),
                                          );
                                    }
                                    return;
                                  }
                                }
                                setDialogState(
                                  () => _savedAddresses.removeAt(i),
                                );
                                setState(() {});
                              },
                            ),
                          );
                        },
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Tutup'),
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah'),
                  onPressed: () async {
                    final picked = await Navigator.of(ctx)
                        .push<LocationSelection>(
                          AppRoute<LocationSelection>(
                            builder: (_) => const LocationPickerPage(),
                          ),
                        );
                    if (picked == null || !ctx.mounted) return;
                    final labelCtrl = TextEditingController(text: 'Rumah');
                    final detailCtrl = TextEditingController(
                      text: picked.location.address,
                    );
                    final added = await showDialog<bool>(
                      context: ctx,
                      builder: (innerCtx) => AlertDialog(
                        title: const Text('Simpan Alamat'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextField(
                              controller: labelCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Label (contoh: Rumah)',
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: detailCtrl,
                              maxLines: 2,
                              decoration: const InputDecoration(
                                labelText: 'Alamat Lengkap',
                              ),
                            ),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(innerCtx, false),
                            child: const Text('Batal'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(innerCtx, true),
                            child: const Text('Simpan'),
                          ),
                        ],
                      ),
                    );
                    if (added == true &&
                        labelCtrl.text.trim().isNotEmpty &&
                        detailCtrl.text.trim().isNotEmpty) {
                      try {
                        final created = await ApiService.createAddress(
                          label: labelCtrl.text.trim(),
                          alamat: detailCtrl.text.trim(),
                          latitude: picked.location.latitude,
                          longitude: picked.location.longitude,
                          village: picked.location.village,
                          district: picked.location.district,
                          city: picked.location.city,
                          province: picked.location.province,
                          postalCode: picked.location.postalCode,
                          destinationId: picked.destination?.id,
                          destinationLabel: picked.destination?.label,
                        );
                        setDialogState(
                          () => _savedAddresses.insert(0, created),
                        );
                        setState(() {});
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Alamat berhasil disimpan ke database.',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Gagal menyimpan alamat: $e'),
                            ),
                          );
                        }
                      }
                    }
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  IconData _themeIcon(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => Icons.desktop_windows_outlined,
      ThemeMode.light => Icons.wb_sunny_outlined,
      ThemeMode.dark => Icons.nightlight_round,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final themeProvider = context.watch<ThemeProvider>();
    final auth = context.watch<AuthProvider>();
    final nav = context.read<NavigationProvider>();
    final avatarUrl = ApiConfig.resolveMedia(auth.avatarUrl);
    final avatarBusy = auth.isAvatarBusy;

    final displayName = _nameController.text.trim().isEmpty
        ? 'Pelanggan TaniMart'
        : _nameController.text.trim();
    final handle = _nicknameController.text.trim().isEmpty
        ? 'pelanggantanimart'
        : _nicknameController.text.trim().toLowerCase();

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: cs.primary.withValues(alpha: 0.15),
              child: Icon(Icons.eco, size: 18, color: cs.primary),
            ),
            const SizedBox(width: 8),
            Text(
              'TaniMart',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<ThemeMode>(
            tooltip: 'Pilih Tema',
            icon: Icon(_themeIcon(themeProvider.mode)),
            initialValue: themeProvider.mode,
            onSelected: (mode) => themeProvider.setMode(mode),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: ThemeMode.system,
                child: Row(
                  children: [
                    Icon(Icons.desktop_windows_outlined, size: 20),
                    SizedBox(width: 10),
                    Text('Ikuti Sistem'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: ThemeMode.light,
                child: Row(
                  children: [
                    Icon(Icons.wb_sunny_outlined, size: 20),
                    SizedBox(width: 10),
                    Text('Tema Terang'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: ThemeMode.dark,
                child: Row(
                  children: [
                    Icon(Icons.nightlight_round, size: 20),
                    SizedBox(width: 10),
                    Text('Tema Gelap'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Foto Profil terpisah di tengah + tombol CRUD
              Center(
                child: Stack(
                  children: [
                    Semantics(
                      button: true,
                      enabled: !avatarBusy,
                      label: avatarUrl != null
                          ? 'Ganti foto profil'
                          : 'Tambah foto profil',
                      child: CircleAvatar(
                        radius: 44,
                        backgroundColor: cs.primaryContainer,
                        child: avatarUrl != null
                            ? ClipOval(
                                child: ProductImage(
                                  url: avatarUrl,
                                  cacheWidth: 220,
                                  borderRadius: BorderRadius.circular(999),
                                  fallback: Icon(
                                    Icons.person,
                                    size: 46,
                                    color: cs.onPrimaryContainer,
                                  ),
                                ),
                              )
                            : Icon(
                                Icons.person,
                                size: 46,
                                color: cs.onPrimaryContainer,
                              ),
                      ),
                    ),
                    if (avatarBusy)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CircleAvatar(
                            radius: 44,
                            backgroundColor: cs.surface.withValues(alpha: 0.65),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: cs.primary,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: InkWell(
                        key: const Key('active-profile-avatar-edit'),
                        onTap: avatarBusy ? null : _showAvatarCrudSheet,
                        borderRadius: BorderRadius.circular(20),
                        child: CircleAvatar(
                          radius: 15,
                          backgroundColor: cs.primary,
                          child: Icon(
                            Icons.camera_alt_outlined,
                            size: 16,
                            color: cs.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                displayName,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '@$handle',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),

              // Tabel Identitas (CRUD)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nama Lengkap',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _nicknameController,
                        decoration: const InputDecoration(
                          labelText: 'Nama Panggilan',
                          prefixIcon: Icon(Icons.alternate_email),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _saveIdentity,
                        icon: const Icon(Icons.save_outlined, size: 18),
                        label: const Text('Simpan Perubahan'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Tabel Aktivitas
              Text(
                '• Aktivitas',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.receipt_long_outlined,
                        color: cs.primary,
                      ),
                      title: const Text('Pesanan Saya'),
                      subtitle: const Text('Riwayat dan status pengiriman'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => nav.select(AppTab.orders),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.shopping_bag_outlined,
                        color: cs.primary,
                      ),
                      title: const Text('Keranjang'),
                      subtitle: const Text('Lanjutkan belanja yang tersimpan'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => nav.select(AppTab.cart),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.location_on_outlined,
                        color: cs.primary,
                      ),
                      title: const Text('Alamat Tersimpan'),
                      subtitle: Text(
                        '${_savedAddresses.length} alamat tersimpan',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _showAddressCrudDialog,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tabel Aktivitas Akun (tepat di atas taskbar)
              Text(
                '• Aktivitas Akun',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: cs.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.login, size: 18),
                          const SizedBox(width: 8),
                          const Text('Masuk terakhir'),
                          const Spacer(),
                          Text(
                            _formatLastLogin(),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.devices_outlined, size: 18),
                          const SizedBox(width: 8),
                          const Text('Perangkat'),
                          const Spacer(),
                          Text(
                            _deviceName(),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: cs.error,
                            foregroundColor: cs.onError,
                          ),
                          onPressed: () async => auth.signOut(),
                          icon: const Icon(Icons.logout, size: 18),
                          label: const Text('Akhiri sesi / Ganti akun'),
                        ),
                      ),
                    ],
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

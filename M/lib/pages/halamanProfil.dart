import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/ui.dart';
import '../providers/auth_provider.dart';
import '../widgets/motion/spring_press.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../widgets/status/state_views.dart';
import '../widgets/profil/profil_avatar.dart';
import '../widgets/profil/profil_delete_button.dart';
import '../widgets/profil/profil_info_row.dart';
import '../widgets/profil/profil_section_header.dart';
import '../widgets/profil/profil_userid_row.dart';

/// Halaman tampilan akun / profil pengguna.
///
/// Mengadaptasi struktur dua bagian ("Info profil" dan "Info pribadi"),
/// avatar lingkaran dengan aksi ubah foto, User ID dengan salin clipboard,
/// serta aksi destruktif "Tutup akun" dengan dialog konfirmasi ganda.
///
/// Semua data diambil dari [AuthProvider] yang sudah ada. Aksi yang butuh
/// backend (update nama, email, foto, hapus akun) disediakan sebagai callback
/// placeholder dan siap dihubungkan ke service bila endpoint tersedia.
class HalamanProfil extends StatelessWidget {
  const HalamanProfil({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    // State: memuat saat inisialisasi sesi.
    if (auth.isInitializing) {
      return Scaffold(
        backgroundColor: p.background,
        body: const LoadingView(message: 'Memuat profil...'),
      );
    }

    // State: gagal memeriksa sesi.
    if (auth.sessionError != null) {
      return Scaffold(
        backgroundColor: p.background,
        body: ErrorView(
          title: 'Tidak dapat memuat profil',
          message: auth.sessionError!,
          onRetry: auth.retrySession,
        ),
      );
    }

    // State: tidak ada data user (kosong).
    if (!auth.isAuthenticated || auth.user == null) {
      return Scaffold(
        backgroundColor: p.background,
        body: EmptyView(
          icon: Icons.person_off_outlined,
          title: 'Data profil tidak tersedia',
          message: 'Silakan masuk untuk melihat detail akun.',
          actionLabel: 'Masuk',
          onAction: () {},
        ),
      );
    }

    final name = auth.displayName;
    final email = auth.email;
    final userId = auth.userId;
    final initial = profilInitial(name);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: const Text('Profil'),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xl,
            AppSpacing.xxxl,
          ),
          child: Column(
            children: [
              // Header avatar + nama.
              StaggeredEntrance(
                playKey: 'profil-header',
                child: Column(
                  children: [
                    ProfilAvatar(
                      initial: initial,
                      radius: 52,
                      imageUrl: null,
                      onEditPhoto: () => _onEditPhoto(context),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.headlineSmall?.copyWith(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        email,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    SpringPress(
                      scale: 0.94,
                      child: OutlinedButton.icon(
                        onPressed: () => _onEditPhoto(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: p.brandText,
                          side: BorderSide(color: p.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        icon: const Icon(
                          Icons.camera_alt_rounded,
                          size: 16,
                        ),
                        label: const Text('Ubah foto profil'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xxl),

              // Bagian 1: Info profil.
              StaggeredEntrance(
                index: 1,
                playKey: 'profil-info-section',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ProfilSectionHeader(
                      title: 'Info profil',
                      withInfoIcon: true,
                    ),
                    AppCardProfil(
                      child: Column(
                        children: [
                          ProfilInfoRow(
                            icon: Icons.person_outline_rounded,
                            label: 'Nama lengkap',
                            value: name,
                            onTap: () => _onEditName(context, name),
                          ),
                          Divider(height: 1, color: p.border),
                          ProfilInfoRow(
                            icon: Icons.email_outlined,
                            label: 'Email',
                            value: email.isNotEmpty ? email : '-',
                            onTap: () => _onEditEmail(context, email),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xxl),

              // Bagian 2: Info pribadi.
              StaggeredEntrance(
                index: 2,
                playKey: 'profil-pribadi-section',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ProfilSectionHeader(
                      title: 'Info pribadi',
                      withInfoIcon: true,
                    ),
                    AppCardProfil(
                      child: Column(
                        children: [
                          ProfilUserIdRow(
                            userId: userId,
                            onCopy: () {},
                          ),
                          Divider(height: 1, color: p.border),
                          ProfilInfoRow(
                            icon: Icons.event_outlined,
                            label: 'Tanggal bergabung',
                            value: _formatJoined(auth.user),
                            onTap: null,
                          ),
                          Divider(height: 1, color: p.border),
                          ProfilInfoRow(
                            icon: Icons.lock_outline_rounded,
                            label: 'Status akun',
                            value: 'Aktif',
                            onTap: null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.xxl),

              // Aksi destruktif di bagian bawah.
              StaggeredEntrance(
                index: 3,
                playKey: 'profil-delete-action',
                child: ProfilDeleteButton(
                  onConfirmDelete: () async {
                    // Placeholder: belum ada endpoint hapus akun di ApiService.
                    // Kembalikan false sehingga snackbar gagal ditampilkan,
                    // menandakan aksi perlu dihubungkan ke backend.
                    return false;
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onEditPhoto(BuildContext context) {
    showAppSnack(
      context,
      'Ubah foto profil akan tersedia segera (butuh backend upload gambar).',
    );
  }

  void _onEditName(BuildContext context, String currentName) {
    showAppSnack(
      context,
      'Edit nama akan tersedia segera (butuh backend update profil).',
    );
  }

  void _onEditEmail(BuildContext context, String currentEmail) {
    showAppSnack(
      context,
      'Edit email akan tersedia segera (butuh backend update profil).',
    );
  }

  String _formatJoined(Map<String, dynamic>? user) {
    if (user == null) return '-';
    final raw =
        user['created_at'] ?? user['createdAt'] ?? user['tanggal_bergabung'];
    if (raw == null) return '-';
    return raw.toString();
  }
}

/// Kartu konten profil tanpa padding eksternal (dikelola caller).
class AppCardProfil extends StatelessWidget {
  const AppCardProfil({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: p.border),
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: child,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../core/utils/ui.dart';
import '../providers/address_provider.dart';
import '../services/address_store.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/inline_banner.dart';
import '../widgets/state_views.dart';
import 'address_form_page.dart';

/// Buku alamat pelanggan. Alamat utama dipakai otomatis saat checkout agar
/// pelanggan tidak perlu mengetik alamat baru setiap memesan produk.
class AddressBookPage extends StatefulWidget {
  const AddressBookPage({super.key});

  @override
  State<AddressBookPage> createState() => _AddressBookPageState();
}

class _AddressBookPageState extends State<AddressBookPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AddressProvider>().load();
    });
  }

  Future<void> _refresh() =>
      context.read<AddressProvider>().load(force: true);

  Future<void> _openForm([SavedAddress? address]) async {
    final saved = await Navigator.of(context).push<bool>(
      AppRoute<bool>(builder: (_) => AddressFormPage(initial: address)),
    );
    if (!mounted || saved != true) return;
    showAppSnack(
      context,
      address == null
          ? 'Alamat pengiriman berhasil ditambahkan.'
          : 'Alamat pengiriman berhasil diperbarui.',
    );
  }

  Future<void> _setDefault(SavedAddress address) async {
    final id = address.id;
    if (id == null) return;
    final error = await context.read<AddressProvider>().setDefaultAddress(id);
    if (!mounted) return;
    if (error != null) {
      showAppSnack(context, error, error: true);
    } else {
      showAppSnack(context, 'Alamat utama berhasil diperbarui.');
    }
  }

  Future<void> _delete(SavedAddress address) async {
    final id = address.id;
    if (id == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Hapus alamat ini?',
      message:
          'Alamat ${address.label?.trim().isNotEmpty == true ? '"${address.label}"' : address.name} '
          'akan dihapus dari buku alamat.',
      confirmLabel: 'Hapus',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final error = await context.read<AddressProvider>().deleteAddress(id);
    if (!mounted) return;
    if (error != null) {
      showAppSnack(context, error, error: true);
    } else {
      showAppSnack(context, 'Alamat pengiriman berhasil dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AddressProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    Widget body;
    if (provider.isLoading && provider.addresses.isEmpty) {
      body = const LoadingView(message: 'Memuat alamat pengiriman...');
    } else if (provider.errorMessage != null &&
        provider.addresses.isEmpty &&
        !provider.hasLoaded) {
      body = ErrorView(
        message: provider.errorMessage!,
        onRetry: _refresh,
      );
    } else {
      final addresses = provider.addresses;
      body = RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: p.brandSoft,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.auto_awesome_outlined,
                    size: 18,
                    color: p.brandText,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Alamat utama akan otomatis dipakai saat checkout, '
                      'jadi Anda tidak perlu mengetik alamat baru setiap memesan.',
                      style: text.bodySmall?.copyWith(
                        color: p.brandText,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (provider.errorMessage != null) ...[
              const SizedBox(height: AppSpacing.md),
              InlineBanner(
                message: provider.errorMessage!,
                icon: Icons.info_outline_rounded,
                actionLabel: 'Muat ulang',
                onAction: _refresh,
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            if (addresses.isEmpty)
              EmptyView(
                scrollable: false,
                icon: Icons.location_on_outlined,
                title: 'Belum ada alamat pengiriman',
                message:
                    'Tambahkan alamat utama agar checkout berikutnya terisi otomatis.',
                actionLabel: 'Tambah Alamat',
                onAction: () => _openForm(),
              )
            else
              for (final address in addresses) ...[
                _AddressCard(
                  address: address,
                  busy: provider.isSaving,
                  onEdit: address.id == null
                      ? null
                      : () => _openForm(address),
                  onSetDefault: address.id == null ||
                          address.isDefault ||
                          provider.isSaving
                      ? null
                      : () => _setDefault(address),
                  onDelete: address.id == null || provider.isSaving
                      ? null
                      : () => _delete(address),
                ),
                if (address != addresses.last)
                  const SizedBox(height: AppSpacing.md),
              ],
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Alamat Pengiriman'),
        titleSpacing: 20,
      ),
      body: SafeArea(top: false, child: body),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
          child: PrimaryButton(
            label: provider.isSaving ? 'Menyimpan...' : 'Tambah Alamat',
            icon: Icons.add_location_alt_outlined,
            loading: provider.isSaving,
            onPressed: provider.isSaving ? null : () => _openForm(),
          ),
        ),
      ),
    );
  }
}

class _AddressCard extends StatelessWidget {
  const _AddressCard({
    required this.address,
    required this.busy,
    this.onEdit,
    this.onSetDefault,
    this.onDelete,
  });

  final SavedAddress address;
  final bool busy;
  final VoidCallback? onEdit;
  final VoidCallback? onSetDefault;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final label = address.label?.trim() ?? '';
    final region = [
      address.village,
      address.district,
      address.city,
      address.province,
      address.postalCode,
    ].whereType<String>().map((e) => e.trim()).where((e) => e.isNotEmpty).join(', ');

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label.isNotEmpty ? label : 'Alamat Pengiriman',
                  style: text.titleMedium,
                ),
              ),
              if (address.isDefault)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: p.brandSoft,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    'Utama',
                    style: text.labelSmall?.copyWith(
                      color: p.brandText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.person_outline_rounded, size: 17, color: p.textMuted),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  address.name,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 17,
                color: p.textMuted,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      address.address,
                      style: text.bodyMedium?.copyWith(
                        color: p.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    if (region.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        region,
                        style: text.bodySmall?.copyWith(color: p.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (onEdit != null || onSetDefault != null || onDelete != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Divider(height: 1, color: p.border),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              children: [
                if (onSetDefault != null)
                  TextButton.icon(
                    onPressed: busy ? null : onSetDefault,
                    icon: const Icon(Icons.star_outline_rounded, size: 17),
                    label: const Text('Jadikan Utama'),
                  ),
                if (onEdit != null)
                  TextButton.icon(
                    onPressed: busy ? null : onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Ubah'),
                  ),
                if (onDelete != null)
                  TextButton.icon(
                    onPressed: busy ? null : onDelete,
                    style: TextButton.styleFrom(foregroundColor: p.danger),
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Hapus'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/utils/formatters.dart';
import '../core/utils/order_status.dart';
import '../models/order.dart';
import '../models/payment_transaction.dart';
import '../providers/payment_provider.dart';
import '../widgets/app_button.dart';
import '../widgets/app_card.dart';
import '../widgets/inline_banner.dart';
import '../widgets/option_tile.dart';
import '../widgets/state_views.dart';
import 'payment_instruction_page.dart';

class BankSelectionPage extends StatefulWidget {
  const BankSelectionPage({super.key, required this.order});

  final OrderModel order;

  @override
  State<BankSelectionPage> createState() => _BankSelectionPageState();
}

class _BankSelectionPageState extends State<BankSelectionPage> {
  String? _selectedBank;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final payment = context.read<PaymentProvider>();
      payment.loadBanks();
      payment.loadPayment(widget.order.id);
    });
  }

  Future<void> _confirm(BankOption bank) async {
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Konfirmasi pembayaran'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pesanan #${widget.order.id}'),
                const SizedBox(height: 8),
                Text('Bank: ${bank.name}'),
                Text('Jenis: ${bank.type}'),
                const Divider(height: 20),
                Text(
                  'Total pembayaran',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
                Text(
                  formatRupiah(widget.order.totalHarga),
                  style: Theme.of(dialogContext).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Nominal total berasal dari hasil validasi backend.',
                  style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                    color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Buat Instruksi'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;

    final provider = context.read<PaymentProvider>();
    final payment = await provider.startPayment(widget.order.id, bank.code);
    if (!mounted || payment == null) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PaymentInstructionPage(
          order: widget.order,
          initialPayment: payment,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PaymentProvider>();
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    Widget body;
    if (provider.isLoadingBanks || provider.isLoadingPayment) {
      body = const LoadingView();
    } else if (provider.errorMessage != null) {
      body = ErrorView(
        message: provider.errorMessage!,
        onRetry: () {
          provider.loadBanks();
          provider.loadPayment(widget.order.id);
        },
      );
    } else {
      final activeBanks = provider.banks.where((bank) => bank.active).toList();
      body = ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Konfirmasi pesanan', style: text.titleMedium),
                const SizedBox(height: 12),
                _Line('Nomor pesanan', '#${widget.order.id}'),
                _Line('Subtotal', formatRupiah(widget.order.subtotal)),
                _Line('Ongkos kirim', formatRupiah(widget.order.ongkir)),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(child: Text('Total', style: text.titleSmall)),
                    Text(
                      formatRupiah(widget.order.totalHarga),
                      style: text.titleMedium?.copyWith(color: p.brandText),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (provider.payment != null) ...[
            const SizedBox(height: 12),
            InlineBanner(
              title: provider.payment!.statusLabel,
              message:
                  'Transaksi sebelumnya masih tersimpan untuk pesanan ini.',
              tone: provider.payment!.isSettlement
                  ? StatusTone.success
                  : StatusTone.info,
              icon: Icons.receipt_long_outlined,
              actionLabel: 'Lihat instruksi',
              onAction: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PaymentInstructionPage(
                      order: widget.order,
                      initialPayment: provider.payment,
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 16),
          Text('Pilih bank', style: text.titleSmall),
          const SizedBox(height: 8),
          if (!provider.isConfigured)
            InlineBanner(
              title: 'Pembayaran belum aktif',
              message:
                  'Konfigurasi Midtrans Sandbox belum tersedia. Hubungi pengelola aplikasi.',
              tone: StatusTone.warning,
              icon: Icons.info_outline_rounded,
            )
          else if (activeBanks.isEmpty)
            const EmptyView(
              icon: Icons.account_balance_outlined,
              title: 'Bank belum tersedia',
              message: 'Tidak ada bank transfer yang aktif untuk merchant ini.',
            )
          else
            for (final bank in activeBanks) ...[
              OptionTile(
                title: bank.name,
                subtitle: '${bank.type} · ${bank.paymentType}',
                leading: _BankWordmark(
                  code: bank.code,
                  selected: _selectedBank == bank.code,
                ),
                selected: _selectedBank == bank.code,
                onTap: () => setState(() => _selectedBank = bank.code),
              ),
              const SizedBox(height: 8),
            ],
        ],
      );
    }

    final selected = provider.banks
        .where((bank) => bank.code == _selectedBank && bank.active)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran Transfer Bank')),
      body: body,
      bottomNavigationBar: selected == null
          ? null
          : Container(
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: PrimaryButton(
                    label: 'Lanjutkan',
                    icon: Icons.arrow_forward_rounded,
                    trailing: formatRupiah(widget.order.totalHarga),
                    loading: provider.isStarting,
                    onPressed: () => _confirm(selected),
                  ),
                ),
              ),
            ),
    );
  }
}

class _BankWordmark extends StatelessWidget {
  const _BankWordmark({required this.code, required this.selected});

  final String code;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final label = switch (code) {
      'mandiri' => 'Mandiri',
      'permata' => 'Permata',
      _ => code.toUpperCase(),
    };

    return Container(
      width: 52,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? p.brand : p.neutralSoft,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: selected ? p.brand : p.border),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.visible,
        style: text.labelSmall?.copyWith(
          color: selected ? p.onBrand : p.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(color: p.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: text.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

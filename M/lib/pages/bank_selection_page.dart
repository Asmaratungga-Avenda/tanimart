import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/navigation/app_route.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_palette.dart';
import '../core/utils/formatters.dart';
import '../core/utils/order_status.dart';
import '../core/utils/ui.dart';
import '../models/order.dart';
import '../models/payment_transaction.dart';
import '../providers/payment_provider.dart';
import '../widgets/app/app_button.dart';
import '../widgets/app/app_card.dart';
import '../widgets/status/inline_banner.dart';
import '../widgets/motion/staggered_entrance.dart';
import '../widgets/payment/bank_wordmark.dart';
import '../widgets/payment/payment_components.dart';
import '../widgets/payment/payment_history_tile.dart';
import '../widgets/status/state_views.dart';
import '../widgets/status/status_badge.dart';
import 'payment_instruction_page.dart';

class BankSelectionPage extends StatefulWidget {
  const BankSelectionPage({super.key, required this.order});

  final OrderModel order;

  @override
  State<BankSelectionPage> createState() => _BankSelectionPageState();
}

class _BankSelectionPageState extends State<BankSelectionPage> {
  static const double _maxContentWidth = 560;

  String? _selectedBank;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final payment = context.read<PaymentProvider>();
      payment.clearForOrder(widget.order.id);
      payment.loadBanks();
      payment.loadPayment(widget.order.id);
    });
  }

  void _select(String code) {
    if (_selectedBank == code) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedBank = code);
  }

  void _openInstruction(PaymentTransactionModel payment) {
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => PaymentInstructionPage(
          order: widget.order,
          initialPayment: payment,
        ),
      ),
    );
  }

  Future<bool> _confirmSheet(BankOption bank) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: AppMotion.enter,
        reverseDuration: AppMotion.exit,
      ),
      builder: (sheetContext) {
        final p = sheetContext.palette;
        final text = Theme.of(sheetContext).textTheme;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    BankWordmark(code: bank.code, name: bank.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Konfirmasi pembayaran',
                            style: text.titleMedium,
                          ),
                          Text(
                            'Pesanan #${widget.order.id}',
                            style: text.bodySmall?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: p.neutralSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Metode pembayaran',
                              style: text.bodySmall?.copyWith(
                                color: p.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${bank.name} · ${bank.type}',
                              style: text.titleSmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Total',
                            style: text.bodySmall?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatRupiah(widget.order.totalHarga),
                            style: text.titleMedium?.copyWith(
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Nominal mengikuti total pesanan yang sudah divalidasi backend.',
                  style: text.bodySmall?.copyWith(color: p.textSecondary),
                ),
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Buat Instruksi Pembayaran',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => Navigator.pop(sheetContext, true),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(sheetContext, false),
                    child: const Text('Batal'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    return result ?? false;
  }

  Future<void> _confirm(BankOption bank) async {
    final confirmed = await _confirmSheet(bank);
    if (!confirmed || !mounted) return;

    final provider = context.read<PaymentProvider>();
    final payment = await provider.startPayment(widget.order.id, bank.code);
    if (!mounted) return;
    if (payment == null) {
      showAppSnack(
        context,
        provider.errorMessage ?? 'Instruksi pembayaran belum dapat dibuat.',
        error: true,
      );
      return;
    }
    await Navigator.of(context).pushReplacement(
      AppRoute<void>(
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
    final activeBanks = provider.banks.where((bank) => bank.active).toList();
    final latestPayment = provider.payment?.orderId == widget.order.id
        ? provider.payment
        : null;
    final selected = activeBanks
        .where((bank) => bank.code == _selectedBank)
        .firstOrNull;

    Widget body;
    if (provider.isLoadingBanks && provider.banks.isEmpty) {
      body = const LoadingView(message: 'Memuat metode pembayaran...');
    } else if (provider.banks.isEmpty && provider.errorMessage != null) {
      body = ErrorView(
        message: provider.errorMessage!,
        onRetry: () {
          provider.loadBanks();
          provider.loadPayment(widget.order.id);
        },
      );
    } else {
      body = RefreshIndicator(
        onRefresh: () async {
          await provider.loadBanks();
          await provider.loadPayment(widget.order.id);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _OrderSummary(order: widget.order),
                    if (latestPayment != null) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Pembayaran terakhir',
                              style: text.titleSmall,
                            ),
                          ),
                          if (provider.isLoadingPayment)
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.brandText,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      PaymentHistoryTile(
                        payment: latestPayment,
                        isActive: latestPayment.isPending,
                        onOpenInstruction: () =>
                            _openInstruction(latestPayment),
                      ),
                    ],
                    if (provider.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      InlineBanner(
                        message: provider.errorMessage!,
                        icon: Icons.info_outline_rounded,
                        tone: StatusTone.warning,
                        actionLabel: 'Muat ulang',
                        onAction: () {
                          provider.loadBanks();
                          provider.loadPayment(widget.order.id);
                        },
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Text('Pilih bank', style: text.titleSmall),
                        ),
                        if (provider.isConfigured && activeBanks.isNotEmpty)
                          Text(
                            '${activeBanks.length} tersedia',
                            style: text.labelSmall?.copyWith(
                              color: p.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Transfer melalui Virtual Account atau Bill Payment Mandiri.',
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    if (!provider.isConfigured)
                      InlineBanner(
                        title: 'Pembayaran belum aktif',
                        message:
                            'Konfigurasi Midtrans Sandbox belum tersedia. Hubungi pengelola aplikasi.',
                        tone: StatusTone.warning,
                        icon: Icons.info_outline_rounded,
                      )
                    else if (activeBanks.isEmpty)
                      AppCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              Icons.account_balance_outlined,
                              size: 28,
                              color: p.textSecondary,
                            ),
                            const SizedBox(height: 8),
                            Text('Bank belum tersedia', style: text.titleSmall),
                            const SizedBox(height: 4),
                            Text(
                              'Tidak ada bank transfer yang aktif untuk merchant ini.',
                              textAlign: TextAlign.center,
                              style: text.bodySmall?.copyWith(
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      for (final group in [
                        (
                          title: 'Transfer Bank',
                          items: activeBanks
                              .where((b) =>
                                  b.paymentType == 'bank_transfer' ||
                                  b.paymentType == 'echannel')
                              .toList(),
                        ),
                        (
                          title: 'QR & E-Wallet',
                          items: activeBanks
                              .where((b) =>
                                  b.paymentType == 'qris' ||
                                  b.paymentType == 'gopay' ||
                                  b.paymentType == 'shopeepay')
                              .toList(),
                        ),
                      ])
                        if (group.items.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              group.title,
                              style: text.labelMedium?.copyWith(
                                color: p.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          AppCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                for (var i = 0; i < group.items.length; i++) ...[
                                  if (i > 0)
                                    const Divider(
                                      height: 1,
                                      indent: 84,
                                      endIndent: 16,
                                    ),
                                  StaggeredEntrance(
                                    index: i,
                                    playKey: 'bank-${group.items[i].code}',
                                    child: BankOptionTile(
                                      code: group.items[i].code,
                                      name: group.items[i].name,
                                      type: group.items[i].type,
                                      selected:
                                          _selectedBank == group.items[i].code,
                                      onTap: () => _select(group.items[i].code),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                    ],
                    if (selected == null &&
                        provider.isConfigured &&
                        activeBanks.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            Icons.touch_app_outlined,
                            size: 16,
                            color: p.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Pilih salah satu bank untuk melanjutkan.',
                              style: text.bodySmall?.copyWith(
                                color: p.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: body,
      bottomNavigationBar: AnimatedSize(
        duration: selected == null
            ? AppMotion.exit
            : AppMotion.interaction,
        curve: selected == null ? AppMotion.exitCurve : AppMotion.standard,
        alignment: Alignment.topCenter,
        child: selected == null
            ? const SizedBox(width: double.infinity)
            : Container(
                decoration: BoxDecoration(
                  color: p.surface,
                  border: Border(top: BorderSide(color: p.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: _maxContentWidth,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Text(
                                  selected.name,
                                  style: text.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  ' · ${selected.type}',
                                  style: text.bodySmall?.copyWith(
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            PrimaryButton(
                              label: 'Lanjutkan',
                              icon: Icons.arrow_forward_rounded,
                              trailing: formatRupiah(widget.order.totalHarga),
                              loading: provider.isStarting,
                              onPressed: () => _confirm(selected),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _OrderSummary extends StatelessWidget {
  const _OrderSummary({required this.order});

  final OrderModel order;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pesanan #${order.id}',
                  style: text.labelMedium?.copyWith(color: p.textSecondary),
                ),
              ),
              StatusBadge.order(order.status),
            ],
          ),
          const SizedBox(height: 10),
          PaymentAmount(amount: formatRupiah(order.totalHarga), fontSize: 26),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MiniAmount(
                  label: 'Subtotal',
                  value: formatRupiah(order.subtotal),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MiniAmount(
                  label: 'Ongkos kirim',
                  value: formatRupiah(order.ongkir),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniAmount extends StatelessWidget {
  const _MiniAmount({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall?.copyWith(color: p.textSecondary)),
        const SizedBox(height: 1),
        Text(
          value,
          style: text.bodySmall?.copyWith(
            fontWeight: FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

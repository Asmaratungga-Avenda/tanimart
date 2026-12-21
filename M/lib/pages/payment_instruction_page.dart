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
import '../widgets/payment/bank_wordmark.dart';
import '../widgets/payment/payment_components.dart';
import '../widgets/payment/qris_code_box.dart';
import '../widgets/status/state_views.dart';
import 'bank_selection_page.dart';

class PaymentInstructionPage extends StatefulWidget {
  const PaymentInstructionPage({
    super.key,
    required this.order,
    this.initialPayment,
  });

  final OrderModel order;
  final PaymentTransactionModel? initialPayment;

  @override
  State<PaymentInstructionPage> createState() => _PaymentInstructionPageState();
}

class _PaymentInstructionPageState extends State<PaymentInstructionPage> {
  static const double _maxContentWidth = 560;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<PaymentProvider>().loadPayment(widget.order.id);
    });
  }

  Future<void> _refresh(BuildContext context) async {
    final provider = context.read<PaymentProvider>();
    await provider.refreshPayment(widget.order.id);
    if (!context.mounted) return;
    final error = provider.errorMessage;
    if (error != null) {
      showAppSnack(context, error, error: true);
    } else {
      showAppSnack(context, 'Status pembayaran diperbarui');
    }
  }

  void _openBankSelection(BuildContext context) {
    Navigator.of(context).pushReplacement(
      AppRoute<void>(builder: (_) => BankSelectionPage(order: widget.order)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PaymentProvider>();
    final providerPayment = provider.payment?.orderId == widget.order.id
        ? provider.payment
        : null;
    final payment = providerPayment ?? widget.initialPayment;
    final p = context.palette;

    if (provider.isLoadingPayment && payment == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Instruksi Pembayaran')),
        body: const LoadingView(message: 'Memuat instruksi pembayaran...'),
      );
    }

    if (payment == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Instruksi Pembayaran')),
        body: ErrorView(
          message:
              provider.errorMessage ?? 'Instruksi pembayaran belum tersedia.',
          onRetry: () => provider.loadPayment(widget.order.id),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Instruksi Pembayaran'),
        actions: [
          IconButton(
            tooltip: 'Perbarui status pembayaran',
            onPressed: provider.isRefreshing ? null : () => _refresh(context),
            icon: provider.isRefreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _refresh(context),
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
                    _PaymentStatusHero(payment: payment),
                    const SizedBox(height: 12),
                    _PaymentDetailCard(payment: payment),
                    if (payment.isPending &&
                        payment.instructions.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Icon(
                            Icons.format_list_numbered_rounded,
                            size: 18,
                            color: p.brandText,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Cara pembayaran',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      PaymentStepList(steps: payment.instructions),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.sync_rounded,
                            size: 15,
                            color: p.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Status dapat diperbarui otomatis. Gunakan tombol Refresh jika pembayaran belum terdeteksi.',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: p.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    _TransactionDetails(payment: payment),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _bottomBar(context, provider, payment),
    );
  }

  Widget _bottomBar(
    BuildContext context,
    PaymentProvider provider,
    PaymentTransactionModel payment,
  ) {
    final p = context.palette;
    final Widget actions;
    if (payment.isPending) {
      actions = PrimaryButton(
        label: 'Refresh Status',
        icon: Icons.refresh_rounded,
        loading: provider.isRefreshing,
        onPressed: () => _refresh(context),
      );
    } else if (payment.isSettlement) {
      actions = PrimaryButton(
        label: 'Kembali ke Pesanan',
        icon: Icons.receipt_long_outlined,
        onPressed: () => Navigator.of(context).pop(),
      );
    } else {
      final canRetry = OrderStatus.canPay(widget.order.status);
      actions = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canRetry) ...[
            PrimaryButton(
              label: 'Bayar Ulang',
              icon: Icons.restart_alt_rounded,
              onPressed: () => _openBankSelection(context),
            ),
            const SizedBox(height: 8),
          ],
          SecondaryButton(
            label: 'Kembali ke Pesanan',
            icon: Icons.receipt_long_outlined,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxContentWidth),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: actions,
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentStatusHero extends StatelessWidget {
  const _PaymentStatusHero({required this.payment});

  final PaymentTransactionModel payment;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final tone = payment.statusTone;
    final (background, foreground) = p.tonePair(tone);
    final icon = payment.isSettlement
        ? Icons.check_circle_outline_rounded
        : payment.isPending
        ? Icons.schedule_outlined
        : payment.isExpired
        ? Icons.timer_off_outlined
        : Icons.error_outline_rounded;
    final message = payment.isSettlement
        ? payment.paidAt != null
              ? 'Pembayaran diterima pada ${formatDateTime(payment.paidAt)}.'
              : 'Pembayaran Anda sudah kami terima.'
        : payment.isPending
        ? 'Selesaikan pembayaran sebelum batas waktu berakhir.'
        : payment.isExpired
        ? 'Batas waktu pembayaran sudah lewat. Nomor pembayaran ini tidak dapat digunakan lagi.'
        : payment.isCancelled
        ? 'Transaksi ini dibatalkan. Silakan buat pembayaran baru.'
        : payment.isDenied
        ? 'Pembayaran ditolak oleh bank. Periksa metode lalu coba lagi.'
        : 'Instruksi pembayaran gagal dibuat. Silakan coba lagi.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  payment.displayStatusLabel,
                  style: text.titleSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: text.bodySmall?.copyWith(color: p.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentDetailCard extends StatelessWidget {
  const _PaymentDetailCard({required this.payment});

  final PaymentTransactionModel payment;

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
              BankWordmark(code: payment.bank, name: payment.bankName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      payment.bankName.isEmpty
                          ? payment.bank.toUpperCase()
                          : payment.bankName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      payment.paymentTypeLabel.isEmpty
                          ? 'Transfer bank'
                          : payment.paymentTypeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: p.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 14),
          PaymentAmount(
            amount: formatRupiah(payment.grossAmount),
            label: payment.isPending
                ? 'Total yang harus dibayar'
                : 'Total pembayaran',
            fontSize: 25,
          ),
          if (payment.isPending) ...[
            const SizedBox(height: 16),
            if (payment.isQris) ...[
              QrisCodeBox(payment: payment),
            ] else if (payment.isEwallet) ...[
              _EwalletActionBox(payment: payment),
            ] else if (payment.isMandiri) ...[
              PaymentCodeField(
                label: 'Biller Code',
                value: payment.billerCode ?? '',
                helper: 'Pilih menu Bill Payment di Mandiri.',
              ),
              const SizedBox(height: 10),
              PaymentCodeField(
                label: 'Bill Key',
                value: payment.billKey ?? '',
                helper: 'Gunakan bersama Biller Code di atas.',
              ),
            ] else
              PaymentCodeField(
                label: payment.primaryCodeLabel,
                value: payment.primaryCodeValue,
                helper: 'Salin nomor ini ke menu Transfer → Virtual Account.',
              ),
            if (payment.expiryTime != null) ...[
              const SizedBox(height: 12),
              PaymentCountdown(expiryTime: payment.expiryTime),
            ],
          ] else if (!payment.isSettlement) ...[
            const SizedBox(height: 12),
            InlineBanner(
              message: payment.isExpired
                  ? 'Transaksi pembayaran lama sudah kedaluwarsa.'
                  : 'Pembayaran ini tidak dapat dilanjutkan dengan metode lama.',
              tone: StatusTone.danger,
              icon: Icons.block_outlined,
            ),
          ],
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 10),
          PaymentInfoRow('Dibuat', formatDateTime(payment.transactionTime)),
          PaymentInfoRow('Kedaluwarsa', formatDateTime(payment.expiryTime)),
          if (payment.paidAt != null)
            PaymentInfoRow(
              'Dibayar',
              formatDateTime(payment.paidAt),
              bottomPadding: 0,
            ),
        ],
      ),
    );
  }
}

class _TransactionDetails extends StatefulWidget {
  const _TransactionDetails({required this.payment});

  final PaymentTransactionModel payment;

  @override
  State<_TransactionDetails> createState() => _TransactionDetailsState();
}

class _TransactionDetailsState extends State<_TransactionDetails> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        const Divider(height: 1),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text('Detail transaksi', style: text.titleSmall),
                  ),
                  Text(
                    _expanded ? 'Tutup' : 'Lihat',
                    style: text.labelMedium?.copyWith(
                      color: p.brandText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    size: 18,
                    color: p.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: _expanded ? AppMotion.enter : AppMotion.exit,
          curve: _expanded ? AppMotion.enterCurve : AppMotion.exitCurve,
          alignment: Alignment.topCenter,
          child: !_expanded
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(
                    children: [
                      PaymentInfoRow(
                        'Order ID Midtrans',
                        widget.payment.midtransOrderId ?? '-',
                      ),
                      PaymentInfoRow(
                        'Transaction ID',
                        widget.payment.midtransTransactionId ?? '-',
                        bottomPadding: 0,
                      ),
                    ],
                  ),
                ),
        ),
        const Divider(height: 1),
      ],
    );
  }
}

class _EwalletActionBox extends StatelessWidget {
  const _EwalletActionBox({required this.payment});

  final PaymentTransactionModel payment;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final link = payment.deeplinkUrl?.trim();
    final label = payment.bankName.isEmpty
        ? payment.bank.toUpperCase()
        : payment.bankName;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.neutralSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pembayaran via $label',
            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            link != null && link.isNotEmpty
                ? 'Gunakan tautan pembayaran $label di bawah ini untuk menyelesaikan transaksi.'
                : 'Tautan pembayaran $label belum tersedia. Periksa status atau gunakan metode lain jika kedaluwarsa.',
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
          if (link != null && link.isNotEmpty) ...[
            const SizedBox(height: 10),
            PrimaryButton(
              label: 'Buka $label',
              icon: Icons.open_in_new_rounded,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: link));
                showAppSnack(
                  context,
                  'Tautan $label disalin. Buka aplikasi $label untuk melanjutkan.',
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

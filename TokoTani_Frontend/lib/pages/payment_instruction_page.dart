import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../widgets/state_views.dart';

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
  Timer? _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PaymentProvider>().loadPayment(widget.order.id);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    final payment =
        context.read<PaymentProvider>().payment ?? widget.initialPayment;
    if (payment?.expiryTime == null) return;
    final expiry = DateTime.tryParse(payment!.expiryTime!);
    if (expiry == null) return;
    final next = expiry.difference(DateTime.now());
    if (next == _remaining) return;
    if (!mounted) return;
    setState(() {
      _remaining = next.isNegative ? Duration.zero : next;
    });
  }

  Future<void> _copy(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$label berhasil disalin')));
  }

  String get _countdown {
    final hours = _remaining.inHours;
    final minutes = _remaining.inMinutes.remainder(60);
    final seconds = _remaining.inSeconds.remainder(60);
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PaymentProvider>();
    final payment = provider.payment ?? widget.initialPayment;
    final p = context.palette;
    final text = Theme.of(context).textTheme;

    if (provider.isLoadingPayment && payment == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Instruksi Pembayaran')),
        body: const LoadingView(),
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

    final tone = payment.isSettlement
        ? StatusTone.success
        : payment.isPending
        ? StatusTone.info
        : StatusTone.danger;

    return Scaffold(
      appBar: AppBar(title: const Text('Instruksi Pembayaran')),
      body: RefreshIndicator(
        onRefresh: () => provider.refreshPayment(widget.order.id),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            InlineBanner(
              title: payment.statusLabel,
              message: payment.isPending
                  ? 'Selesaikan pembayaran sebelum batas waktu berakhir.'
                  : 'Status diperbarui dari Midtrans.',
              tone: tone,
              icon: payment.isSettlement
                  ? Icons.check_circle_outline_rounded
                  : Icons.schedule_outlined,
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(payment.bankName, style: text.titleLarge),
                  Text(
                    payment.paymentTypeLabel,
                    style: text.bodySmall?.copyWith(color: p.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  if (payment.isMandiri) ...[
                    _CopyLine(
                      label: 'Biller Code',
                      value: payment.billerCode ?? '-',
                      onCopy: () =>
                          _copy(payment.billerCode ?? '', 'Biller Code'),
                    ),
                    const SizedBox(height: 10),
                    _CopyLine(
                      label: 'Bill Key',
                      value: payment.billKey ?? '-',
                      onCopy: () => _copy(payment.billKey ?? '', 'Bill Key'),
                    ),
                  ] else ...[
                    _CopyLine(
                      label: 'Nomor Virtual Account',
                      value: payment.vaNumber ?? '-',
                      onCopy: () => _copy(
                        payment.vaNumber ?? '',
                        'Nomor Virtual Account',
                      ),
                    ),
                  ],
                  const Divider(height: 24),
                  _InfoLine(
                    'Nominal pembayaran',
                    formatRupiah(payment.grossAmount),
                    emphasize: true,
                  ),
                  _InfoLine(
                    'Waktu transaksi',
                    formatDateTime(payment.transactionTime),
                  ),
                  _InfoLine(
                    'Batas pembayaran',
                    formatDateTime(payment.expiryTime),
                  ),
                  if (payment.isPending &&
                      payment.expiryTime != null &&
                      _remaining != Duration.zero)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.infoSoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Sisa waktu: $_countdown',
                        textAlign: TextAlign.center,
                        style: text.titleSmall?.copyWith(color: p.brandText),
                      ),
                    ),
                  if (payment.paidAt != null)
                    _InfoLine(
                      'Waktu pembayaran',
                      formatDateTime(payment.paidAt),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Petunjuk pembayaran', style: text.titleSmall),
                  const SizedBox(height: 10),
                  for (var i = 0; i < payment.instructions.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 24,
                            child: Text(
                              '${i + 1}.',
                              style: text.bodySmall?.copyWith(
                                color: p.brandText,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              payment.instructions[i],
                              style: text.bodyMedium,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Identitas transaksi', style: text.titleSmall),
                  const SizedBox(height: 10),
                  _InfoLine(
                    'Order ID Midtrans',
                    payment.midtransOrderId ?? '-',
                  ),
                  _InfoLine(
                    'Transaction ID',
                    payment.midtransTransactionId ?? '-',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: p.surface,
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: payment.isPending
                ? PrimaryButton(
                    label: 'Refresh Status',
                    icon: Icons.refresh_rounded,
                    loading: provider.isRefreshing,
                    onPressed: () => provider.refreshPayment(widget.order.id),
                  )
                : SecondaryButton(
                    label: 'Kembali ke Pesanan',
                    icon: Icons.receipt_long_outlined,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
          ),
        ),
      ),
    );
  }
}

class _CopyLine extends StatelessWidget {
  const _CopyLine({
    required this.label,
    required this.value,
    required this.onCopy,
  });

  final String label;
  final String value;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.neutralSoft,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: text.bodySmall?.copyWith(color: p.textSecondary)),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  value,
                  style: text.titleLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Salin $label',
                onPressed: onCopy,
                icon: const Icon(Icons.copy_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine(this.label, this.value, {this.emphasize = false});

  final String label;
  final String value;
  final bool emphasize;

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
            width: 120,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(color: p.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: emphasize
                  ? text.titleSmall?.copyWith(color: p.brandText)
                  : text.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

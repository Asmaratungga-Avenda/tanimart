import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import '../../models/payment_transaction.dart';
import 'bank_wordmark.dart';
import 'payment_components.dart';

/// Judul kelompok pada riwayat pembayaran.
class PaymentHistoryGroupLabel extends StatelessWidget {
  const PaymentHistoryGroupLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 12,
            decoration: BoxDecoration(
              color: p.brand,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: p.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Satu payment attempt pada riwayat. Ringkasan selalu terlihat; rincian
/// dibuka sesuai kebutuhan agar daftar tidak terasa padat.
class PaymentHistoryTile extends StatefulWidget {
  const PaymentHistoryTile({
    super.key,
    required this.payment,
    required this.onOpenInstruction,
    this.isLatest = false,
    this.isActive = false,
  });

  final PaymentTransactionModel payment;
  final VoidCallback onOpenInstruction;
  final bool isLatest;
  final bool isActive;

  @override
  State<PaymentHistoryTile> createState() => _PaymentHistoryTileState();
}

class _PaymentHistoryTileState extends State<PaymentHistoryTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final payment = widget.payment;
    final tone = payment.statusTone;

    return Container(
      decoration: BoxDecoration(
        color: widget.isActive ? p.brandSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        BankWordmark(
                          code: payment.bank,
                          name: payment.bankName,
                          compact: true,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      payment.bankName.isEmpty
                                          ? payment.bank.toUpperCase()
                                          : payment.bankName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (widget.isLatest) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.brand,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        'Terbaru',
                                        style: text.labelSmall?.copyWith(
                                          color: p.onBrand,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                payment.paymentTypeLabel.isEmpty
                                    ? 'Transfer bank'
                                    : payment.paymentTypeLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodySmall?.copyWith(
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatRupiah(payment.grossAmount),
                              style: text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              formatDate(payment.transactionTime),
                              style: text.bodySmall?.copyWith(
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          _expanded
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          size: 18,
                          color: p.textSecondary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    PaymentStatusChip(
                      label: payment.displayStatusLabel,
                      tone: tone,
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
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 16),
                        PaymentInfoRow('Metode', payment.paymentTypeLabel),
                        PaymentInfoRow(
                          'Dibuat',
                          formatDateTime(payment.transactionTime),
                        ),
                        PaymentInfoRow(
                          'Kedaluwarsa',
                          formatDateTime(payment.expiryTime),
                        ),
                        if (payment.paidAt != null)
                          PaymentInfoRow(
                            'Dibayar',
                            formatDateTime(payment.paidAt),
                            bottomPadding: 4,
                          ),
                        if (payment.isPending && payment.isMandiri) ...[
                          const SizedBox(height: 8),
                          PaymentCodeField(
                            label: 'Biller Code',
                            value: payment.billerCode ?? '',
                            dense: true,
                            emphasized: false,
                          ),
                          const SizedBox(height: 8),
                          PaymentCodeField(
                            label: 'Bill Key',
                            value: payment.billKey ?? '',
                            dense: true,
                            emphasized: false,
                          ),
                        ] else if (payment.isPending &&
                            payment.hasPrimaryCode) ...[
                          const SizedBox(height: 8),
                          PaymentCodeField(
                            label: payment.primaryCodeLabel,
                            value: payment.primaryCodeValue,
                            dense: true,
                            emphasized: false,
                          ),
                        ],
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: widget.onOpenInstruction,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                            ),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 17,
                            ),
                            label: const Text('Lihat instruksi'),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

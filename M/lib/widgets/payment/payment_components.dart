import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/order_status.dart';
import '../../core/utils/ui.dart';
import '../../models/payment_transaction.dart';
import '../motion/spring_press.dart';

/// Presentasi status transaksi Midtrans. Tidak mengubah state machine apa pun;
/// hanya memetakan status backend ke nada visual dan label yang konsisten.
extension PaymentStatusPresentation on PaymentTransactionModel {
  bool get isFailed =>
      isExpired ||
      isCancelled ||
      isDenied ||
      status == 'failure' ||
      status == 'failed';

  StatusTone get statusTone {
    if (isSettlement) return StatusTone.success;
    if (isPending) return StatusTone.info;
    if (isFailed) return StatusTone.danger;
    return StatusTone.neutral;
  }

  String get displayStatusLabel {
    if (statusLabel.trim().isNotEmpty) return statusLabel.trim();
    return switch (status) {
      'pending' => 'Menunggu Pembayaran',
      'settlement' => 'Pembayaran Berhasil',
      'expire' => 'Pembayaran Kedaluwarsa',
      'cancel' => 'Pembayaran Dibatalkan',
      'deny' => 'Pembayaran Ditolak',
      'failure' || 'failed' => 'Gagal Membuat Pembayaran',
      _ => 'Status Tidak Diketahui',
    };
  }

  bool get hasPrimaryCode =>
      (isMandiri ? billerCode : vaNumber)?.trim().isNotEmpty ?? false;

  String get primaryCodeLabel =>
      isMandiri ? 'Biller Code' : 'Nomor Virtual Account';

  String get primaryCodeValue =>
      (isMandiri ? billerCode : vaNumber)?.trim() ?? '';
}

/// Lencana status pembayaran dengan penanda titik agar tidak bergantung warna.
class PaymentStatusChip extends StatelessWidget {
  const PaymentStatusChip({super.key, required this.label, required this.tone});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = context.palette.tonePair(tone);
    final text = Theme.of(context).textTheme;
    return Semantics(
      label: 'Status pembayaran: $label',
      child: AnimatedContainer(
        duration: AppMotion.interaction,
        curve: AppMotion.standard,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: AppMotion.interaction,
              curve: AppMotion.standard,
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: foreground,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: AnimatedDefaultTextStyle(
                duration: AppMotion.interaction,
                curve: AppMotion.standard,
                style:
                    text.labelSmall?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ) ??
                    const TextStyle(),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nominal pembayaran dengan label dan keterangan opsional.
class PaymentAmount extends StatelessWidget {
  const PaymentAmount({
    super.key,
    required this.amount,
    this.label = 'Total pembayaran',
    this.caption,
    this.fontSize = 24,
  });

  final String amount;
  final String label;
  final String? caption;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.bodySmall?.copyWith(color: p.textSecondary)),
        const SizedBox(height: 2),
        Text(
          amount,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.headlineSmall?.copyWith(
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        if (caption != null) ...[
          const SizedBox(height: 2),
          Text(
            caption!,
            style: text.bodySmall?.copyWith(color: p.textSecondary),
          ),
        ],
      ],
    );
  }
}

/// Baris label-nilai untuk rincian transaksi.
class PaymentInfoRow extends StatelessWidget {
  const PaymentInfoRow(
    this.label,
    this.value, {
    super.key,
    this.emphasize = false,
    this.bottomPadding = 8,
  });

  final String label;
  final String value;
  final bool emphasize;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: text.bodySmall?.copyWith(color: p.textSecondary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 5,
            child: Text(
              value.trim().isEmpty ? '-' : value,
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

/// Nomor pembayaran (VA / Biller Code / Bill Key) sebagai fokus utama.
///
/// Menyediakan tombol salin dengan umpan balik ganda: label tombol berubah
/// menjadi "Tersalin" dan snackbar singkat muncul.
class PaymentCodeField extends StatefulWidget {
  const PaymentCodeField({
    super.key,
    required this.label,
    required this.value,
    this.helper,
    this.dense = false,
    this.emphasized = true,
  });

  final String label;
  final String value;
  final String? helper;
  final bool dense;
  final bool emphasized;

  @override
  State<PaymentCodeField> createState() => _PaymentCodeFieldState();
}

class _PaymentCodeFieldState extends State<PaymentCodeField> {
  Timer? _resetTimer;
  bool _copied = false;

  bool get _canCopy {
    final value = widget.value.trim();
    return value.isNotEmpty && value != '-';
  }

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  Future<void> _copy() async {
    if (!_canCopy) return;
    await Clipboard.setData(ClipboardData(text: widget.value.trim()));
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _copied = true);
    _resetTimer?.cancel();
    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
    showAppSnack(context, '${widget.label} disalin');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final borderColor = widget.emphasized
        ? p.brand.withValues(alpha: 0.32)
        : p.border;
    final fillColor = widget.emphasized ? p.brandSoft : p.neutralSoft;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(14, 10, 10, 12),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  style: text.labelMedium?.copyWith(color: p.textSecondary),
                ),
              ),
              if (_canCopy)
                SpringPress(
                  scale: 0.94,
                  child: TextButton.icon(
                    onPressed: _copy,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      visualDensity: VisualDensity.compact,
                      foregroundColor: p.brandText,
                    ),
                    icon: AnimatedSwitcher(
                      duration: AppMotion.micro,
                      transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                      child: Icon(
                        _copied ? Icons.check_rounded : Icons.copy_rounded,
                        key: ValueKey<bool>(_copied),
                        size: 16,
                      ),
                    ),
                    label: AnimatedSwitcher(
                      duration: AppMotion.micro,
                      switchInCurve: AppMotion.enterCurve,
                      switchOutCurve: AppMotion.exitCurve,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(scale: animation, child: child),
                      ),
                      child: Text(
                        _copied ? 'Tersalin' : 'Salin',
                        key: ValueKey<bool>(_copied),
                        style: text.labelMedium?.copyWith(
                          color: p.brandText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: EdgeInsets.only(top: _canCopy ? 0 : 4, right: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SelectableText(
                _canCopy ? widget.value.trim() : '-',
                style: text.titleLarge?.copyWith(
                  fontSize: widget.dense ? 19 : 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: widget.dense ? 0.9 : 1.3,
                  color: p.textPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          if (widget.helper != null && widget.helper!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, right: 4),
              child: Text(
                widget.helper!,
                style: text.bodySmall?.copyWith(color: p.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hitung mundur dari `expiry_time` backend. Berhenti di nol, tidak pernah
/// memperpanjang waktu sendiri.
class PaymentCountdown extends StatefulWidget {
  const PaymentCountdown({super.key, required this.expiryTime, this.now});

  final String? expiryTime;

  /// Sumber waktu yang dapat diganti pada pengujian timer.
  final DateTime Function()? now;

  @override
  State<PaymentCountdown> createState() => _PaymentCountdownState();
}

class _PaymentCountdownState extends State<PaymentCountdown> {
  Timer? _timer;
  Duration _remaining = Duration.zero;

  DateTime get _currentTime => (widget.now ?? DateTime.now)();

  DateTime? get _expiry {
    final raw = widget.expiryTime?.trim();
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  @override
  void initState() {
    super.initState();
    _sync(notify: false);
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant PaymentCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.expiryTime != widget.expiryTime) {
      _sync(notify: false);
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = null;
    if (_expiry == null || _remaining == Duration.zero) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _sync());
  }

  void _sync({bool notify = true}) {
    final expiry = _expiry;
    if (expiry == null) {
      _timer?.cancel();
      _remaining = Duration.zero;
      return;
    }
    final next = expiry.difference(_currentTime);
    final clamped = next.isNegative ? Duration.zero : next;
    if (!notify) {
      _remaining = clamped;
      return;
    }
    if (clamped == Duration.zero) {
      _timer?.cancel();
      _timer = null;
    }
    final expiredNow = clamped == Duration.zero && _remaining != Duration.zero;
    if (!expiredNow && clamped.inSeconds == _remaining.inSeconds) return;
    if (!mounted) return;
    setState(() => _remaining = clamped);
  }

  String get _digits {
    if (_remaining == Duration.zero) return '00:00:00';
    final hours = _remaining.inHours;
    final minutes = _remaining.inMinutes.remainder(60);
    final seconds = _remaining.inSeconds.remainder(60);
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_expiry == null) return const SizedBox.shrink();
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final expired = _remaining == Duration.zero;
    final urgent = !expired && _remaining <= const Duration(minutes: 5);
    final soon =
        !expired && !urgent && _remaining <= const Duration(minutes: 15);
    final tone = expired || urgent
        ? StatusTone.danger
        : soon
        ? StatusTone.warning
        : StatusTone.info;
    final (background, foreground) = p.tonePair(tone);

    return Semantics(
      label: expired
          ? 'Waktu pembayaran sudah habis'
          : 'Sisa waktu pembayaran $_digits',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              expired ? Icons.timer_off_outlined : Icons.schedule_outlined,
              size: 20,
              color: foreground,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    expired ? 'Waktu pembayaran habis' : 'Sisa waktu',
                    style: text.bodySmall?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    expired
                        ? 'Buat pembayaran baru untuk melanjutkan.'
                        : 'Batas ${formatDateTime(widget.expiryTime)}',
                    style: text.bodySmall?.copyWith(color: p.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              expired ? 'Habis' : _digits,
              style: text.titleMedium?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Daftar langkah pembayaran berurutan tanpa kartu tambahan per langkah.
class PaymentStepList extends StatelessWidget {
  const PaymentStepList({super.key, required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == steps.length - 1 ? 0 : 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: p.brandSoft,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.brand.withValues(alpha: 0.24)),
                  ),
                  child: Text(
                    '${i + 1}',
                    style: text.labelSmall?.copyWith(
                      color: p.brandText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      steps[i],
                      style: text.bodyMedium?.copyWith(height: 1.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

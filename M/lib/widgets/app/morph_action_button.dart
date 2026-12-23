import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../motion/spring_press.dart';

enum _MorphPhase { idle, loading, success }

/// Tombol aksi yang berubah bentuk sesuai hasil nyata dari server:
/// idle → loading (menunggu [Future]) → sukses (centang) atau kembali idle
/// bila gagal. Tidak ada status sukses palsu; fase sukses hanya muncul saat
/// [onPressed] mengembalikan `true`.
class MorphActionButton extends StatefulWidget {
  const MorphActionButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailing,
    this.successLabel = 'Berhasil',
    this.loadingLabel,
    this.successHold = AppMotion.successHold,
    this.onSuccess,
    this.enabled = true,
    this.expanded = true,
  });

  final String label;

  /// Aksi nyata (API). Kembalikan `true` hanya bila server menerima.
  final Future<bool> Function()? onPressed;

  final IconData? icon;

  /// Teks di sisi kanan, misalnya total harga.
  final String? trailing;

  final String successLabel;

  /// Label saat menunggu. Default mempertahankan [label] agar tidak ada
  /// perubahan teks yang membingungkan.
  final String? loadingLabel;

  /// Lama fase sukses tampil sebelum kembali idle / memanggil [onSuccess].
  final Duration successHold;

  /// Dipanggil setelah fase sukses selesai (mis. lanjut ke halaman berikut).
  final VoidCallback? onSuccess;

  final bool enabled;
  final bool expanded;

  @override
  State<MorphActionButton> createState() => _MorphActionButtonState();
}

class _MorphActionButtonState extends State<MorphActionButton> {
  _MorphPhase _phase = _MorphPhase.idle;
  bool _running = false;

  bool get _active => widget.enabled && widget.onPressed != null;

  Future<void> _run() async {
    final handler = widget.onPressed;
    if (handler == null || !_active || _running) return;

    final onSuccess = widget.onSuccess;
    final successHold = widget.successHold;

    _running = true;
    if (mounted) setState(() => _phase = _MorphPhase.loading);

    var ok = false;
    try {
      ok = await handler();
    } catch (error, stack) {
      if (mounted) setState(() => _phase = _MorphPhase.idle);
      _running = false;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'MorphActionButton',
          context: ErrorDescription('menjalankan ${widget.label}'),
        ),
      );
      return;
    }

    if (!ok) {
      if (mounted) setState(() => _phase = _MorphPhase.idle);
      _running = false;
      return;
    }

    // Fase sukses hanya ditampilkan bila tombol masih terpasang. `onSuccess`
    // tetap dipanggil meskipun tombol sudah dilepas dari tree (mis. daftar
    // aksi berubah setelah aksi berhasil) agar alur lanjutan tidak hilang.
    if (mounted) {
      setState(() => _phase = _MorphPhase.success);
      await Future<void>.delayed(successHold);
    }

    _running = false;
    if (onSuccess != null) {
      onSuccess();
    } else if (mounted) {
      setState(() => _phase = _MorphPhase.idle);
    }
  }

  String get _semanticLabel =>
      _phase == _MorphPhase.success ? widget.successLabel : widget.label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    final success = _phase == _MorphPhase.success;

    final background = !_active
        ? p.neutralSoft
        : success
        ? p.successSoft
        : p.brand;
    final foreground = !_active
        ? p.textSecondary
        : success
        ? p.success
        : p.onBrand;

    final duration = AppMotion.enabled(context)
        ? AppMotion.interaction
        : Duration.zero;

    final content = AnimatedSwitcher(
      duration: duration,
      switchInCurve: AppMotion.enterCurve,
      switchOutCurve: AppMotion.exitCurve,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey<_MorphPhase>(_phase),
        child: _buildContent(text, foreground),
      ),
    );

    return SpringPress(
      scale: 0.98,
      enabled: _active && _phase == _MorphPhase.idle,
      child: Semantics(
        button: true,
        enabled: _active,
        label: _semanticLabel,
        child: AnimatedContainer(
          duration: duration,
          curve: AppMotion.standard,
          height: 54,
          width: widget.expanded ? double.infinity : null,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _active && _phase == _MorphPhase.idle ? _run : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(TextTheme text, Color foreground) {
    final labelStyle = text.labelLarge?.copyWith(
      color: foreground,
      fontWeight: FontWeight.w600,
    );

    switch (_phase) {
      case _MorphPhase.loading:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: foreground,
              ),
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Flexible(
              child: Text(
                widget.loadingLabel ?? widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labelStyle,
              ),
            ),
          ],
        );
      case _MorphPhase.success:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_rounded, size: 20, color: foreground),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                widget.successLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labelStyle,
              ),
            ),
          ],
        );
      case _MorphPhase.idle:
        return Row(
          mainAxisAlignment: widget.trailing == null
              ? MainAxisAlignment.center
              : MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 19, color: foreground),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.trailing != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Text(
                widget.trailing!,
                maxLines: 1,
                style: labelStyle?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        );
    }
  }
}

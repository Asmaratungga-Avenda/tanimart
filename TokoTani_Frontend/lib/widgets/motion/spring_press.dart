import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';

/// Umpan balik tekan halus: elemen mengecil sedikit saat disentuh lalu kembali
/// dengan kurva pegas. Memakai [Listener], bukan gesture recognizer, sehingga
/// tidak berebut arena gestur dengan InkWell, tombol, atau scroll.
class SpringPress extends StatefulWidget {
  const SpringPress({
    super.key,
    required this.child,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;

  /// Skala saat ditekan. Jangan di bawah 0,94 agar teks tidak kabur.
  final double scale;
  final bool enabled;

  @override
  State<SpringPress> createState() => _SpringPressState();
}

class _SpringPressState extends State<SpringPress> {
  bool _pressed = false;
  Offset? _origin;

  void _release() {
    if (!_pressed) return;
    _origin = null;
    setState(() => _pressed = false);
  }

  void _press(PointerDownEvent event) {
    _origin = event.position;
    if (!_pressed) setState(() => _pressed = true);
  }

  void _move(PointerMoveEvent event) {
    final origin = _origin;
    if (origin == null) return;
    // Geser melewati slop berarti pengguna menggulir, bukan menekan.
    if ((event.position - origin).distance > kTouchSlop) _release();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled || !AppMotion.enabled(context)) return widget.child;

    return Listener(
      onPointerDown: _press,
      onPointerMove: _move,
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1,
        duration: _pressed ? AppMotion.micro : AppMotion.interaction,
        curve: AppMotion.springCurve,
        child: widget.child,
      ),
    );
  }
}

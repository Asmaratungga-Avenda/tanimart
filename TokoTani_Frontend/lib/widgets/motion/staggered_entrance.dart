import 'package:flutter/material.dart';

import '../../core/theme/app_motion.dart';

/// Kemunculan satu item dengan jeda bertahap 40 ms. Animasi hanya diputar
/// sekali per [playKey] sehingga daftar tidak "berkedip" lagi ketika item
/// keluar-masuk viewport saat digulir.
///
/// Bila [playKey] null, animasi diputar setiap widget dibuat ulang. Gunakan
/// kunci unik (mis. `'home-grid-42'`) untuk item daftar.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.playKey,
    this.enabled = true,
  });

  final Widget child;
  final int index;
  final Object? playKey;
  final bool enabled;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  /// Batas memori agar aplikasi panjang tidak menyimpan kunci tanpa henti.
  static const int _maxRemembered = 400;
  static final Set<String> _played = <String>{};

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.entranceFor(widget.index),
  );

  late final Animation<double> _animation = CurvedAnimation(
    parent: _controller,
    curve: Interval(_startFraction, 1, curve: AppMotion.enterCurve),
  );

  bool _started = false;

  double get _startFraction {
    final total = AppMotion.entranceFor(widget.index).inMilliseconds;
    if (total <= 0) return 0;
    return AppMotion.delayFor(widget.index).inMilliseconds / total;
  }

  String? get _playKey => widget.playKey?.toString();

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final key = _playKey;
    final reducedMotion = !AppMotion.enabled(context);
    if (!widget.enabled ||
        reducedMotion ||
        (key != null && _played.contains(key))) {
      _controller.value = 1;
      return;
    }

    if (key != null) {
      if (_played.length >= _maxRemembered) _played.remove(_played.first);
      _played.add(key);
    }
    _controller.forward();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      // Lepas FadeTransition agar item selesai tidak lagi memakai layer
      // komposit saat digulir.
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.value == 1) return widget.child;
    return FadeTransition(
      opacity: _animation,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.05),
          end: Offset.zero,
        ).animate(_animation),
        child: widget.child,
      ),
    );
  }
}

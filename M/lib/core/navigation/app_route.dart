import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// Transisi halaman TaniMart: masuk lembut sedikit lebih lama, keluar lebih
/// cepat. Dipakai untuk semua halaman yang dibuka dari halaman lain sehingga
/// irama navigasi konsisten dan tidak bergantung tema platform.
class AppRoute<T> extends PageRouteBuilder<T> {
  AppRoute({
    required WidgetBuilder builder,
    super.settings,
    super.fullscreenDialog = false,
  }) : super(
         transitionDuration: AppMotion.page,
         reverseTransitionDuration: AppMotion.pageExit,
         pageBuilder: (context, animation, secondaryAnimation) =>
             builder(context),
         transitionsBuilder: (context, animation, secondaryAnimation, child) {
           // Hormati Reduce Motion: halaman langsung tampil tanpa geser.
           if (!AppMotion.enabled(context)) return child;
           final curved = CurvedAnimation(
             parent: animation,
             curve: AppMotion.enterCurve,
             reverseCurve: AppMotion.exitCurve,
           );
           return FadeTransition(
             opacity: curved,
             child: SlideTransition(
               position: Tween<Offset>(
                 begin: const Offset(0, 0.025),
                 end: Offset.zero,
               ).animate(curved),
               child: child,
             ),
           );
         },
       );
}

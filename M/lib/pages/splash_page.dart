import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../widgets/app/app_logo.dart';

/// Layar pembuka saat sesi diperiksa.
class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: p.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppLogo(full: true, size: 120),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'TaniMart',
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(
                color: p.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            Text(
              'Belanja mudah, hasil bumi berkualitas',
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: p.textSecondary),
            ),
            const SizedBox(height: AppSpacing.xxxl),
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: p.brand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';

/// Kolom pencarian berbentuk pil dengan latar putih, sesuai bahasa visual
/// TaniMart. Tombol hapus muncul otomatis saat ada teks; [trailing] dipakai
/// untuk aksi tambahan (misalnya filter) ketika kolom masih kosong.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    this.hint = 'Cari sayur, buah, atau kebutuhan lainnya...',
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.textInputAction = TextInputAction.search,
    this.trailing,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final TextInputAction textInputAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(AppRadius.pill);

    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: color, width: width),
        );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: p.shadow,
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: textInputAction,
        style: Theme.of(context).textTheme.bodyMedium,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: p.textMuted),
          filled: true,
          fillColor: p.card,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: AppIconSize.lg,
            color: p.textSecondary,
          ),
          suffixIcon: ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isNotEmpty) {
                return IconButton(
                  tooltip: 'Hapus pencarian',
                  icon: Icon(
                    Icons.close_rounded,
                    size: AppIconSize.md,
                    color: p.textSecondary,
                  ),
                  onPressed: () {
                    controller.clear();
                    onChanged?.call('');
                  },
                );
              }
              return trailing ?? const SizedBox.shrink();
            },
          ),
          border: border(p.border),
          enabledBorder: border(p.border),
          focusedBorder: border(p.brand, 1.5),
        ),
      ),
    );
  }
}

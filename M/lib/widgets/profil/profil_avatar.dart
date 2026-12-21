import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';

/// Avatar lingkaran pengguna dengan placeholder huruf awal dan indikator edit foto.
class ProfilAvatar extends StatelessWidget {
  const ProfilAvatar({
    super.key,
    required this.initial,
    this.radius = 44,
    this.onEditPhoto,
    this.imageUrl,
  });

  final String initial;
  final double radius;
  final VoidCallback? onEditPhoto;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Container(
          width: radius * 2,
          height: radius * 2,
          decoration: BoxDecoration(
            color: p.sunken,
            shape: BoxShape.circle,
            border: Border.all(color: p.border, width: 1.5),
          ),
          child: ClipOval(
            child: imageUrl == null || imageUrl!.isEmpty
                ? Center(
                    child: Text(
                      initial,
                      style: TextStyle(
                        color: p.brandText,
                        fontWeight: FontWeight.w700,
                        fontSize: radius * 0.45,
                      ),
                    ),
                  )
                : Image.network(
                    imageUrl!,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    errorBuilder: (context, error, stackTrace) => Center(
                      child: Text(
                        initial,
                        style: TextStyle(
                          color: p.brandText,
                          fontWeight: FontWeight.w700,
                          fontSize: radius * 0.45,
                        ),
                      ),
                    ),
                  ),
          ),
        ),
        if (onEditPhoto != null)
          Positioned(
            right: -radius * 0.18,
            bottom: -radius * 0.18,
            child: Container(
              width: radius * 0.62,
              height: radius * 0.62,
              decoration: BoxDecoration(
                color: p.brand,
                shape: BoxShape.circle,
                border: Border.all(color: p.surface, width: 2),
              ),
              child: IconButton(
                icon: const Icon(
                  Icons.camera_alt_rounded,
                  size: 18,
                  color: Colors.white,
                ),
                onPressed: onEditPhoto,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ),
          ),
      ],
    );
  }
}

/// Placeholder huruf awal dari nama lengkap.
String profilInitial(String? name) {
  if (name == null || name.trim().isEmpty) return '?';
  return name.trim().characters.first.toUpperCase();
}

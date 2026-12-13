import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/config/api_config.dart';
import '../core/theme/app_palette.dart';
import '../providers/banner_provider.dart';

class BannerCarousel extends StatelessWidget {
  const BannerCarousel({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => BannerProvider()..load(),
      child: _BannerCarouselView(onTap: onTap),
    );
  }
}

class _BannerCarouselView extends StatefulWidget {
  const _BannerCarouselView({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_BannerCarouselView> createState() => _BannerCarouselViewState();
}

class _BannerCarouselViewState extends State<_BannerCarouselView> {
  static const _autoPlayInterval = Duration(seconds: 5);
  static const _pageDuration = Duration(milliseconds: 450);

  final PageController _pageController = PageController();
  Timer? _autoPlayTimer;

  @override
  void initState() {
    super.initState();
    _autoPlayTimer = Timer.periodic(_autoPlayInterval, (_) {
      if (!mounted || !_pageController.hasClients) return;
      final provider = context.read<BannerProvider>();
      final banners = provider.banners;
      if (banners.length < 2) return;
      final nextPage = (provider.currentPage + 1) % banners.length;
      _pageController.animateToPage(
        nextPage,
        duration: _pageDuration,
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  String? _imageUrl(Map<String, dynamic> banner) {
    return ApiConfig.resolveMedia(
      (banner['url'] ?? banner['gambar'])?.toString(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<BannerProvider>();
    final palette = context.palette;

    if (provider.isLoading) {
      return const _BannerMessage(
        icon: Icons.photo_outlined,
        message: 'Memuat banner...',
      );
    }
    if (provider.banners.isEmpty) {
      return _BannerMessage(
        icon: Icons.image_not_supported_outlined,
        message: provider.errorMessage ?? 'Belum ada banner yang tersedia.',
        onRetry: provider.load,
      );
    }

    return Column(
      children: [
        Material(
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            child: AspectRatio(
              aspectRatio: 2,
              child: PageView.builder(
                controller: _pageController,
                itemCount: provider.banners.length,
                onPageChanged: provider.setCurrentPage,
                itemBuilder: (context, index) {
                  final banner = provider.banners[index];
                  final imageUrl = _imageUrl(banner);
                  if (imageUrl == null) {
                    return const _BannerMessage(
                      icon: Icons.broken_image_outlined,
                      message: 'Gambar banner tidak tersedia.',
                    );
                  }
                  return CachedNetworkImage(
                    imageUrl: imageUrl,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    placeholder: (context, url) => ColoredBox(
                      color: palette.neutralSoft,
                      child: Center(
                        child: Icon(
                          Icons.photo_outlined,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                    errorWidget: (context, url, error) {
                      debugPrint('Unable to load banner image $url: $error');
                      return const _BannerMessage(
                        icon: Icons.broken_image_outlined,
                        message: 'Gambar banner gagal dimuat.',
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
        if (provider.banners.length > 1) ...[
          const SizedBox(height: 10),
          Semantics(
            label:
                'Banner ${provider.currentPage + 1} dari ${provider.banners.length}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(provider.banners.length, (index) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: index == provider.currentPage ? 18 : 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: index == provider.currentPage
                        ? palette.brand
                        : palette.border,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }),
            ),
          ),
        ],
      ],
    );
  }
}

class _BannerMessage extends StatelessWidget {
  const _BannerMessage({
    required this.icon,
    required this.message,
    this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Material(
      color: palette.neutralSoft,
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 2,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 20, color: palette.textSecondary),
                const SizedBox(height: 4),
                Text(
                  message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: palette.textSecondary),
                ),
                if (onRetry != null)
                  TextButton(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text('Coba lagi'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

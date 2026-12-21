import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config/api_config.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_tokens.dart';
import '../../providers/banner_provider.dart';
import '../motion/spring_press.dart';

/// Banner promo beranda. Gambar dari server (bila ada) tampil di balik teks
/// ajakan yang tetap; tanpa banner, bingkai hijau tua memakai ilustrasi daun.
/// Tidak ada klaim promo, harga, atau potongan yang tidak berasal dari server.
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
  static const _cardRadius = 26.0;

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

    return Column(
      children: [
        SpringPress(
          scale: 0.99,
          child: Material(
            color: const Color(0xFF17452B),
            borderRadius: BorderRadius.circular(_cardRadius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              child: SizedBox(
                height: 196,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (provider.banners.isNotEmpty)
                      PageView.builder(
                        controller: _pageController,
                        itemCount: provider.banners.length,
                        onPageChanged: provider.setCurrentPage,
                        itemBuilder: (context, index) {
                          final imageUrl = _imageUrl(provider.banners[index]);
                          if (imageUrl == null) {
                            return const _PromoArtwork();
                          }
                          return CachedNetworkImage(
                            imageUrl: imageUrl,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => ColoredBox(
                              color: palette.brandSoft,
                              child: Center(
                                child: Icon(
                                  Icons.photo_outlined,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                            errorWidget: (context, url, error) {
                              debugPrint(
                                'Unable to load banner image $url: $error',
                              );
                              return const _PromoArtwork();
                            },
                          );
                        },
                      )
                    else
                      const _PromoArtwork(),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Color(0xF217452B),
                            Color(0xD917452B),
                            Color(0x3317452B),
                          ],
                          stops: [0, 0.52, 1],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _PromoLabel(),
                          const SizedBox(height: 10),
                          const Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(text: 'Sayur segar\n'),
                                    TextSpan(
                                      text: 'langsung dari petani',
                                      style: TextStyle(color: BrandColors.lime),
                                    ),
                                  ],
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                  height: 1.18,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                          ),
                          const _PromoAction(),
                        ],
                      ),
                    ),
                  ],
                ),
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
                  duration: AppMotion.micro,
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

class _PromoLabel extends StatelessWidget {
  const _PromoLabel();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: BrandColors.lime,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        'Panen Segar',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: const Color(0xFF1B2E12),
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _PromoAction extends StatelessWidget {
  const _PromoAction();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: BrandColors.lime,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              'Belanja Sekarang',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: const Color(0xFF1B2E12),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.arrow_forward_rounded,
            size: 15,
            color: Color(0xFF1B2E12),
          ),
        ],
      ),
    );
  }
}

/// Ilustrasi pengganti saat server belum menyediakan gambar banner.
class _PromoArtwork extends StatelessWidget {
  const _PromoArtwork();

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -48,
            child: _Circle(
              size: 150,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Positioned(
            right: 26,
            bottom: -54,
            child: _Circle(
              size: 132,
              color: BrandColors.lime.withValues(alpha: 0.16),
            ),
          ),
          Positioned(
            right: 18,
            top: 46,
            child: Icon(
              Icons.eco_rounded,
              size: 92,
              color: BrandColors.lime.withValues(alpha: 0.92),
            ),
          ),
          Positioned(
            right: 96,
            top: 24,
            child: Transform.rotate(
              angle: -0.5,
              child: Icon(
                Icons.eco_rounded,
                size: 44,
                color: Colors.white.withValues(alpha: 0.35),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

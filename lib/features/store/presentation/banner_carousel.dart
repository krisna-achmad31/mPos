import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/utils/product_image.dart';
import '../../../core/widgets/app_layout.dart';
import '../domain/store_entities.dart';

/// Banner promo / produk segera hadir di atas katalog toko. Bergeser otomatis tiap 5 detik.
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key, required this.banners, this.onTap});

  final List<StoreBanner> banners;
  final ValueChanged<StoreBanner>? onTap;

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final _controller = PageController();
  Timer? _timer;
  var _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || widget.banners.length < 2 || !_controller.hasClients) return;
      _controller.animateToPage(
        (_page + 1) % widget.banners.length,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banners = widget.banners;
    if (banners.isEmpty) return const SizedBox.shrink();
    final height = context.deviceClass == DeviceClass.phone ? 150.0 : 180.0;
    return Column(
      children: [
        SizedBox(
          height: height,
          child: PageView.builder(
            controller: _controller,
            itemCount: banners.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (context, i) => BannerCard(banner: banners[i], onTap: widget.onTap),
          ),
        ),
        if (banners.length > 1) ...[
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              for (var i = 0; i < banners.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: i == _page ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page ? Theme.of(context).colorScheme.primary : context.tokens.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Satu banner: gambar di kanan (bila ada), judul dan keterangan di kiri.
class BannerCard extends StatelessWidget {
  const BannerCard({super.key, required this.banner, this.onTap});

  final StoreBanner banner;
  final ValueChanged<StoreBanner>? onTap;

  static Color colorOf(BannerKind kind, ColorScheme scheme) => switch (kind) {
        BannerKind.promo => const Color(0xFFE5484D),
        BannerKind.comingSoon => const Color(0xFF7C3AED),
        BannerKind.info => scheme.primary,
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = colorOf(banner.kind, theme.colorScheme);
    final image = decodeProductImage(banner.imageBase64);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null ? null : () => onTap!(banner),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: AppSpacing.xs,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          banner.kind.label.toUpperCase(),
                          style: theme.textTheme.labelSmall?.copyWith(color: Colors.white, letterSpacing: 0.6),
                        ),
                      ),
                      Text(
                        banner.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                      if (banner.subtitle.isNotEmpty)
                        Text(
                          banner.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.9)),
                        ),
                    ],
                  ),
                ),
              ),
              if (image != null)
                AspectRatio(
                  aspectRatio: 1,
                  child: Image.memory(image, fit: BoxFit.cover, gaplessPlayback: true),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

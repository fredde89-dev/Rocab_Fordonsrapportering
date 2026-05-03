import 'package:flutter/material.dart';

class BrandAssets {
  static const String mark = 'assets/branding/logo_rocab.png';
  static const String poster = 'assets/branding/logo_rocab_poster_v6.png';
}

class BrandLogo extends StatelessWidget {
  final double size;
  final bool showBorder;
  final double radius;

  const BrandLogo({
    super.key,
    this.size = 36,
    this.showBorder = false,
    this.radius = 0.24,
  });

  @override
  Widget build(BuildContext context) {
    final child = ClipRRect(
      borderRadius: BorderRadius.circular(size * radius),
      child: Image.asset(
        BrandAssets.mark,
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );

    if (!showBorder) return child;

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: const Color(0xFF090909),
        borderRadius: BorderRadius.circular(size * (radius + 0.04)),
        border: Border.all(color: Colors.white10),
      ),
      child: child,
    );
  }
}

class BrandPosterLogo extends StatelessWidget {
  final double height;
  final bool framed;

  const BrandPosterLogo({
    super.key,
    this.height = 160,
    this.framed = true,
  });

  @override
  Widget build(BuildContext context) {
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Image.asset(
        BrandAssets.poster,
        fit: BoxFit.contain,
        height: height,
      ),
    );

    if (!framed) return image;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white10),
        color: const Color(0x660E0E0E),
      ),
      child: image,
    );
  }
}

class BrandAppBarTitle extends StatelessWidget {
  final String title;
  final String? subtitle;
  final bool compact;

  const BrandAppBarTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        BrandLogo(size: compact ? 28 : 34, showBorder: true),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 16 : 18,
                ),
              ),
              if (subtitle != null && subtitle!.trim().isNotEmpty)
                Text(
                  subtitle!,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white60,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class BrandHeroCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool compact;
  final bool includePoster;

  const BrandHeroCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.children = const [],
    this.compact = false,
    this.includePoster = false,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final compactMobile = width < 1200;

    if (compactMobile) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: EdgeInsets.all(compact ? 16 : 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(compact ? 22 : 24),
        gradient: const LinearGradient(
          colors: [Color(0xFF5A2200), Color(0xFF171717)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white10),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 22,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const BrandAppBarTitle(
            title: 'Fordonsrapportering',
            subtitle: 'By ROCAB',
          ),
          if (includePoster) ...[
            const SizedBox(height: 14),
            const Center(child: BrandPosterLogo(height: 148)),
          ],
          SizedBox(height: compact ? 12 : 18),
          Text(
            title,
            style: TextStyle(
              fontSize: compact ? 18 : 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          if (children.isNotEmpty) ...[
            SizedBox(height: compact ? 14 : 16),
            ...children,
          ],
        ],
      ),
    );
  }
}

import 'package:dvcr/features/home/domain/home_shorts.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'home_palette.dart';
import 'home_theme.dart';
import 'home_type.dart';

typedef HomeShortImageBuilder = Widget Function(
  BuildContext context,
  VideoModel short,
  Size size,
);

/// Pictogramme Shorts DVCR : pilule 9:16 rouge carton, triangle blanc.
class HomeShortsGlyph extends StatelessWidget {
  final double height;
  final Color color;

  const HomeShortsGlyph({super.key, this.height = 20, this.color = homeRed});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: height * 0.72,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(height * 0.24),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.play_arrow_rounded,
        size: height * 0.62,
        color: Colors.white,
      ),
    );
  }
}

/// Rail horizontal « SHORTS » : cartes 9:16, entre la fiche de la vidéo et
/// les onglets de familles.
class HomeShortsRail extends StatelessWidget {
  static const cardSize = Size(118, 118 * 16 / 9);

  final List<VideoModel> shorts;
  final HomeShortImageBuilder image;
  final ValueChanged<int> onOpen;

  const HomeShortsRail({
    super.key,
    required this.shorts,
    required this.image,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    if (shorts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
            color: homeHairline,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              HomeTheme.gutter,
              14,
              HomeTheme.gutter,
              12,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const HomeShortsGlyph(height: 21),
                const SizedBox(width: 9),
                Text(
                  '${shorts.length}',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: homeGreenBright,
                  ),
                ),
                const SizedBox(width: 8),
                Transform(
                  transform: Matrix4.skewX(-0.2),
                  alignment: Alignment.center,
                  child: Text(
                    'SHORTS',
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 23,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      letterSpacing: 0.3,
                      color: homeInk,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'EN 60 SECONDES',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: HomeType.kicker.copyWith(letterSpacing: 1.4),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: cardSize.height,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
              itemCount: shorts.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) => HomeShortCard(
                short: shorts[i],
                image: image(context, shorts[i], cardSize),
                onTap: () => onOpen(i),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte 9:16 : vignette en couverture, durée, titre 2 lignes et vues sur
/// dégradé vert profond. L’appui se resserre : le lecteur s’ouvre dans
/// la continuité, sans chrome « SHORTS ».
class HomeShortCard extends StatefulWidget {
  final VideoModel short;
  final Widget image;
  final VoidCallback onTap;

  const HomeShortCard({
    super.key,
    required this.short,
    required this.image,
    required this.onTap,
  });

  @override
  State<HomeShortCard> createState() => _HomeShortCardState();
}

class _HomeShortCardState extends State<HomeShortCard> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final short = widget.short;
    final duration = homeShortDurationLabel(short);
    final views = homeShortViewsLabel(short.views);
    return Semantics(
      button: true,
      label: 'Short : ${short.title}',
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.96 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: Container(
            width: HomeShortsRail.cardSize.width,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1F0A1C18),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: homeGreenDeep),
                  widget.image,
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x00062921),
                          Color(0x00062921),
                          Color(0xD9062921),
                        ],
                        stops: [0, 0.45, 1],
                      ),
                    ),
                  ),
                  if (duration.isNotEmpty)
                    Positioned(
                      top: 7,
                      right: 7,
                      child: _Chip(text: duration),
                    ),
                  Positioned(
                    left: 9,
                    right: 9,
                    bottom: 9,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          short.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1.22,
                            color: Colors.white,
                            shadows: const [
                              Shadow(color: Color(0x66000000), blurRadius: 6),
                            ],
                          ),
                        ),
                        if (views.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            views,
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: homeGold,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;

  const _Chip({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xD90A1C18),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

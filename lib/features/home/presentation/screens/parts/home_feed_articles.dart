part of '../home_screen.dart';

int _homeArticleCacheWidth(BuildContext context, double logicalPx) {
  return (logicalPx * MediaQuery.devicePixelRatioOf(context))
      .round()
      .clamp(160, 1440);
}

class _HomeArticleCover extends StatelessWidget {
  final String? url;
  final int cacheWidth;
  final Widget? emptyChild;

  const _HomeArticleCover({
    required this.url,
    required this.cacheWidth,
    this.emptyChild,
  });

  @override
  Widget build(BuildContext context) {
    final src = url?.trim() ?? '';
    if (src.isEmpty) {
      return emptyChild ?? const ColoredBox(color: Color(0xFF151515));
    }
    return DvcrNetworkImage(
      src,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      gaplessPlayback: true,
      filterQuality: FilterQuality.low,
      cacheWidth: cacheWidth,
      errorBuilder: (_, __, ___) =>
          emptyChild ?? const ColoredBox(color: Color(0xFF151515)),
    );
  }
}

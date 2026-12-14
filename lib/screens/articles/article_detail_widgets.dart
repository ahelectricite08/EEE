import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/article_model.dart';
import '../../utils/remote_image_url.dart';
import 'articles_feed_view.dart';
import 'articles_list_widgets.dart';

/// Wix sert souvent du **AVIF** dans `src` (`enc_avif`) : [Image.network] ne le décode pas sur beaucoup d’Android.
/// `data-pin-media` pointe en général vers du JPEG plus large — on le préfère.
String wixStaticUrlWithoutAvif(String url) {
  if (url.isEmpty) return url;
  if (!url.toLowerCase().contains('enc_avif')) return url;
  var s = url.replaceAll(RegExp(r',blur_\d+'), '');
  s = s.replaceAll(RegExp(r',enc_avif,quality_auto', caseSensitive: false), '');
  s = s.replaceAll(RegExp(r',enc_avif'), '');
  return s;
}

/// Résout l’URL affichable pour les `<img>` Wix (lazy-load, srcset, AVIF → JPEG).
String wixArticleResolvedImageUrl(Map<String, String> attrs) {
  String g(String k) => (attrs[k] ?? '').trim();

  bool usableHttp(String s) =>
      s.startsWith('http') && !s.toLowerCase().startsWith('data:');

  final pin = g('data-pin-media');
  if (usableHttp(pin)) {
    return wixStaticUrlWithoutAvif(pin);
  }

  final src = g('src');
  if (usableHttp(src)) return wixStaticUrlWithoutAvif(src);
  if (src.startsWith('//')) return wixStaticUrlWithoutAvif('https:$src');

  for (final k in [
    'data-src',
    'data-lazy-src',
    'data-image',
    'data-url',
    'data-wix-url',
  ]) {
    final u = g(k);
    if (usableHttp(u)) return wixStaticUrlWithoutAvif(u);
  }

  final srcset = g('srcset');
  if (srcset.isNotEmpty) {
    final first = srcset.split(',').first.trim().split(RegExp(r'\s+')).first;
    if (first.startsWith('http')) return wixStaticUrlWithoutAvif(first);
    if (first.startsWith('//')) {
      return wixStaticUrlWithoutAvif('https:$first');
    }
  }

  if (src.isNotEmpty && !src.toLowerCase().startsWith('data:')) {
    return wixStaticUrlWithoutAvif(src);
  }
  return '';
}

Map<String, String> _extensionAttrsToMap(ExtensionContext context) {
  final out = <String, String>{};
  for (final e in context.attributes.entries) {
    out[e.key.toString()] = e.value.toString();
  }
  return out;
}

String _decodeHtmlEntitiesInUrl(String url) {
  if (url.isEmpty) return url;
  return url.replaceAll('&amp;', '&').replaceAll('&#38;', '&').trim();
}

double _parsePositiveDimension(String? raw) {
  if (raw == null) return 0;
  final cleaned = raw.trim().toLowerCase().replaceAll(RegExp(r'px|%'), '');
  if (cleaned.isEmpty || cleaned == 'auto') return 0;
  return double.tryParse(cleaned) ?? 0;
}

/// Ratio w/h depuis attributs Wix ou `w_980,h_653` dans l’URL — réserve la hauteur
/// dès le premier frame (évite le relayout en cascade au scroll).
double _articleImgAspect(Map<String, String> attrs, String url) {
  final w = _parsePositiveDimension(attrs['width']);
  final h = _parsePositiveDimension(attrs['height']);
  if (w > 8 && h > 8) return w / h;

  final dw = _parsePositiveDimension(
    attrs['data-width'] ?? attrs['data-image-width'],
  );
  final dh = _parsePositiveDimension(
    attrs['data-height'] ?? attrs['data-image-height'],
  );
  if (dw > 8 && dh > 8) return dw / dh;

  final m = RegExp(r'w_(\d{2,5}),h_(\d{2,5})').firstMatch(url);
  if (m != null) {
    final ww = double.parse(m.group(1)!);
    final hh = double.parse(m.group(2)!);
    if (ww > 8 && hh > 8) return ww / hh;
  }
  return 16 / 10;
}

/// Image HTML en **bloc** (pas WidgetSpan) : largeur écran bornée, hauteur figée.
class _ArticleHtmlBoundedImage extends StatelessWidget {
  final String url;
  final double aspect;

  const _ArticleHtmlBoundedImage({
    required this.url,
    required this.aspect,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = MediaQuery.sizeOf(context).width;
        var w = constraints.maxWidth;
        if (!w.isFinite || w <= 0) {
          w = (screen - 40).clamp(120.0, 680.0);
        }
        w = w.clamp(120.0, 680.0);
        final ratio = aspect <= 0 ? 16 / 10 : aspect;
        final h = (w / ratio).clamp(80.0, 560.0);
        final cacheW = articleImageCacheWidth(context, w);

        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              width: w,
              height: h,
              child: ColoredBox(
                color: kArticlesIvory,
                child: Image.network(
                  url,
                  width: w,
                  height: h,
                  fit: BoxFit.contain,
                  alignment: Alignment.center,
                  cacheWidth: cacheW,
                  filterQuality: FilterQuality.low,
                  gaplessPlayback: true,
                  headers: const {
                    'User-Agent':
                        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Mobile Safari/537.36',
                  },
                  loadingBuilder: (ctx, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return SizedBox(
                      width: w,
                      height: h,
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: kArticlesProgress,
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!
                                : null,
                          ),
                        ),
                      ),
                    );
                  },
                  errorBuilder: (ctx, error, stackTrace) {
                    if (kDebugMode) {
                      debugPrint('DVCR wix image failed: $url\n$error');
                    }
                    return SizedBox(
                      width: w,
                      height: h,
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 36,
                        color: Colors.grey.shade500,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

Widget _buildWixImgBlock(ExtensionContext context) {
  final raw = wixArticleResolvedImageUrl(_extensionAttrsToMap(context));
  final url = _decodeHtmlEntitiesInUrl(raw);
  if (url.isEmpty) return const SizedBox.shrink();
  final attrs = _extensionAttrsToMap(context);
  return _ArticleHtmlBoundedImage(
    url: url,
    aspect: _articleImgAspect(attrs, url),
  );
}

Widget _buildWixIframe(ExtensionContext context) {
  final src = (context.attributes['src'] ?? '').trim();
  if (src.isEmpty) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          final u = Uri.tryParse(src.startsWith('//') ? 'https:$src' : src);
          if (u != null) {
            await launchUrl(u, mode: LaunchMode.externalApplication);
          }
        },
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            color: kArticlesIvory,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: kArticlesBorder),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.play_circle_outline_rounded,
                color: kArticlesGreenDeep,
                size: 28,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Lire la vidéo',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: kArticlesText,
                  ),
                ),
              ),
              const Icon(Icons.open_in_new_rounded,
                  size: 16, color: kArticlesMuted),
            ],
          ),
        ),
      ),
    ),
  );
}

/// À passer à [Html.extensions] pour les articles Wix (images lazy-load / wixstatic).
/// Images en **bloc** (pas [WidgetSpan]) pour un scroll stable dans un sliver.
List<HtmlExtension> wixArticleHtmlExtensions() => [
      TagExtension(
        tagsToExtend: {'img'},
        builder: _buildWixImgBlock,
      ),
      TagExtension(
        tagsToExtend: {'iframe'},
        builder: _buildWixIframe,
      ),
    ];

/// Blanc page Wix (`#fff`, `white`, `rgb(255,255,255)`) — pas les fonds colorés.
final _wixWhiteBgDeclRe = RegExp(
  r'(?:background-color|background)\s*:\s*'
  r'(?:#fff(?:fff)?|white|'
  r'rgb\(\s*255\s*(?:,\s*|\s+)255\s*(?:,\s*|\s+)255(?:\s*/\s*[\d.%]+)?\s*\)|'
  r'rgba\(\s*255\s*,\s*255\s*,\s*255\s*,\s*[\d.]+\s*\)|'
  r'hsl\(\s*0\s*,\s*0%\s*,\s*100%\s*\))'
  r'(?:\s*!important)?\s*;?',
  caseSensitive: false,
);

String _wixCssWhiteBackgroundsToTransparent(String css) {
  return css.replaceAllMapped(_wixWhiteBgDeclRe, (m) {
    final raw = m.group(0)!;
    final prop = raw.toLowerCase().contains('background-color')
        ? 'background-color'
        : 'background';
    return '$prop:transparent;';
  });
}

/// html / body / article + inline Wix : fond blanc → transparent (un seul ivoire).
String _wixNeutralizeWhitePageBackgrounds(String html) {
  var h = html;
  h = h.replaceAllMapped(
    RegExp(r'<style\b[^>]*>[\s\S]*?</style>', caseSensitive: false),
    (m) {
      var block = _wixCssWhiteBackgroundsToTransparent(m.group(0)!);
      block = block.replaceAllMapped(
        RegExp(
          r'(^|\}|\s)((?:html|body|article)(?:\s*,\s*(?:html|body|article))*)\s*\{([^}]*)\}',
          caseSensitive: false,
        ),
        (mm) {
          final sel = mm.group(2)!;
          var body = mm.group(3)!;
          if (!RegExp(
            r'background(?:-color)?\s*:\s*transparent',
            caseSensitive: false,
          ).hasMatch(body)) {
            body = 'background:transparent;background-color:transparent;$body';
          }
          return '${mm.group(1)}$sel{$body}';
        },
      );
      return block;
    },
  );
  h = h.replaceAllMapped(
    RegExp(r'''\sstyle\s*=\s*(["'])(.*?)\1''',
        caseSensitive: false, dotAll: true),
    (m) {
      final q = m.group(1)!;
      final style = _wixCssWhiteBackgroundsToTransparent(m.group(2)!)
          .replaceAll(RegExp(r';\s*;'), ';')
          .trim();
      if (style.isEmpty) return '';
      return ' style=$q$style$q';
    },
  );
  h = h.replaceAll(
    RegExp(
      r'''\sbgcolor\s*=\s*(["']?)(?:#fff(?:fff)?|white)\1''',
      caseSensitive: false,
    ),
    '',
  );
  return h;
}

/// Retire en fin de HTML les blocs Wix / Ricos vides (lignes vides, rcv-block) → évite le grand blanc au-dessus de « Ouvrir sur dvcr.fr ».
String wixArticleHtmlForDisplay(String raw) {
  var h = _wixNeutralizeWhitePageBackgrounds(raw);
  for (var i = 0; i < 80; i++) {
    final before = h.length;
    h = h.replaceFirst(
      RegExp(
        r'<div\b[^>]*\btype="empty-line"[^>]*>\s*</div>\s*$',
        caseSensitive: false,
      ),
      '',
    );
    h = h.replaceFirst(
      RegExp(
        r'<div\b[^>]*\bdata-hook="rcv-block-last"[^>]*>\s*</div>\s*$',
        caseSensitive: false,
      ),
      '',
    );
    h = h.replaceFirst(
      RegExp(
        r'<div\b[^>]*\btype="paragraph"[^>]*\bdata-hook="rcv-block\d+"[^>]*>\s*</div>\s*$',
        caseSensitive: false,
      ),
      '',
    );
    h = h.replaceFirst(
      RegExp(
        r'<div\b[^>]*\bdata-breakout="normal"[^>]*>\s*<div\b[^>]*>\s*<span\b[^>]*>\s*<br\b[^>]*(?:\s*/)?>\s*</span>\s*</div>\s*</div>\s*$',
        caseSensitive: false,
        dotAll: true,
      ),
      '',
    );
    h = h.replaceFirst(
      RegExp(r'(?:\s|&nbsp;)+$', caseSensitive: false),
      '',
    );
    if (h.length == before) break;
  }
  return h.trimRight();
}

/// URL de une affichable : saute Canva / liens périmés, retire l’AVIF Wix,
/// et remonte les miniatures `w_90` vers le fichier original.
String articleCoverDisplayUrl(String? raw) {
  var u = (raw ?? '').trim();
  if (u.isEmpty || shouldSkipNetworkImageUrl(u)) return '';
  u = upgradeWixStaticMediaUrl(wixStaticUrlWithoutAvif(u));
  if (u.isEmpty || shouldSkipNetworkImageUrl(u)) return '';
  return u;
}

/// Corps de lecture — Inter, interligne large, encre sur ivoire.
TextStyle articleDetailBodyStyle(double fontSize) => GoogleFonts.inter(
      fontSize: fontSize,
      height: 1.68,
      letterSpacing: 0.12,
      color: kArticlesText,
    );

Map<String, Style> articleDetailHtmlStyles(double fontSize) {
  return {
    'html': Style(
      margin: Margins.zero,
      padding: HtmlPaddings.zero,
      backgroundColor: Colors.transparent,
    ),
    'body': Style(
      margin: Margins.zero,
      padding: HtmlPaddings.zero,
      fontSize: FontSize(fontSize),
      fontFamily: GoogleFonts.inter().fontFamily,
      color: kArticlesText,
      lineHeight: const LineHeight(1.68),
      letterSpacing: 0.12,
      backgroundColor: Colors.transparent,
    ),
    'article': Style(backgroundColor: Colors.transparent),
    'div': Style(backgroundColor: Colors.transparent),
    'section': Style(backgroundColor: Colors.transparent),
    'main': Style(backgroundColor: Colors.transparent),
    'header': Style(backgroundColor: Colors.transparent),
    'footer': Style(backgroundColor: Colors.transparent),
    'aside': Style(backgroundColor: Colors.transparent),
    'figure': Style(
      margin: Margins.only(bottom: 16),
      backgroundColor: Colors.transparent,
    ),
    'p': Style(
      margin: Margins.only(bottom: 18),
      lineHeight: const LineHeight(1.68),
      backgroundColor: Colors.transparent,
    ),
    'h1': Style(
      fontSize: FontSize(fontSize + 8),
      fontWeight: FontWeight.w800,
      margin: Margins.only(bottom: 12, top: 8),
      fontFamily: GoogleFonts.barlowCondensed().fontFamily,
      color: kArticlesText,
    ),
    'h2': Style(
      fontSize: FontSize(fontSize + 5),
      fontWeight: FontWeight.w800,
      margin: Margins.only(bottom: 10, top: 8),
      fontFamily: GoogleFonts.barlowCondensed().fontFamily,
      color: kArticlesText,
    ),
    'h3': Style(
      fontSize: FontSize(fontSize + 3),
      fontWeight: FontWeight.w700,
      margin: Margins.only(bottom: 8, top: 6),
      fontFamily: GoogleFonts.barlowCondensed().fontFamily,
      color: kArticlesText,
    ),
    'strong,b': Style(fontWeight: FontWeight.w700),
    'a': Style(
      color: kArticlesGreenDeep,
      textDecoration: TextDecoration.underline,
    ),
    'ul,ol': Style(margin: Margins.only(bottom: 14)),
    'li': Style(margin: Margins.only(bottom: 6)),
    'blockquote': Style(
      border: const Border(
        left: BorderSide(color: kArticlesGreenDeep, width: 2),
      ),
      padding: HtmlPaddings.only(left: 12),
      margin: Margins.only(bottom: 16),
      fontStyle: FontStyle.italic,
      color: kArticlesMuted,
    ),
    'img': Style(
      width: Width.auto(),
      height: Height.auto(),
      display: Display.block,
      margin: Margins.only(bottom: 16),
    ),
  };
}

/// HTML coupé après [paragraphs] blocs de texte, balises parentes refermées
/// puis rouvertes dans la suite — pour glisser la bannière partenaire au milieu
/// sans casser le rendu Wix.
class ArticleHtmlParts {
  final String head;
  final String? tail;

  const ArticleHtmlParts(this.head, [this.tail]);

  bool get hasTail => tail != null && tail!.trim().isNotEmpty;
}

ArticleHtmlParts splitArticleHtmlAfterParagraphs(
  String html, {
  int paragraphs = 2,
}) {
  final src = html.trim();
  if (src.isEmpty || paragraphs < 1) return ArticleHtmlParts(src);
  final at = _nthContentParagraphEnd(src, paragraphs);
  if (at == null || at >= src.length) return ArticleHtmlParts(src);
  final tailRaw = src.substring(at).trimLeft();
  if (_plainLen(tailRaw) < 12) return ArticleHtmlParts(src);
  final headRaw = src.substring(0, at);
  final open =
      _openStack(headRaw).where((t) => t != 'script' && t != 'style').toList();
  final closers = open.reversed.map((t) => '</$t>').join();
  final openers = open.map((t) => '<$t>').join();
  return ArticleHtmlParts('$headRaw$closers', '$openers$tailRaw');
}

int _plainLen(String html) {
  return html
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .length;
}

int? _nthContentParagraphEnd(String html, int n) {
  final p = RegExp(r'<p\b[^>]*>[\s\S]*?</p\s*>', caseSensitive: false);
  var count = 0;
  var sawP = false;
  for (final m in p.allMatches(html)) {
    if (_plainLen(m.group(0)!) < 12) continue;
    sawP = true;
    count++;
    if (count == n) return m.end;
  }
  if (sawP) return null;
  return _nthParagraphDivEnd(html, n);
}

int? _nthParagraphDivEnd(String html, int n) {
  final open = RegExp(
    r'''<div\b[^>]*\btype\s*=\s*(["'])paragraph\1[^>]*>''',
    caseSensitive: false,
  );
  var count = 0;
  for (final m in open.allMatches(html)) {
    final close = _matchingClose(html, m.end, 'div');
    if (close == null) continue;
    if (_plainLen(html.substring(m.start, close)) < 12) continue;
    count++;
    if (count == n) return close;
  }
  return null;
}

int? _matchingClose(String html, int from, String tag) {
  final re = RegExp('<\\s*(/?)\\s*$tag\\b[^>]*>', caseSensitive: false);
  var depth = 1;
  for (final m in re.allMatches(html, from)) {
    depth += m.group(1) == '/' ? -1 : 1;
    if (depth == 0) return m.end;
  }
  return null;
}

const _kVoidTags = {
  'area',
  'base',
  'br',
  'col',
  'embed',
  'hr',
  'img',
  'input',
  'link',
  'meta',
  'param',
  'source',
  'track',
  'wbr',
};

final _kTagRe = RegExp(
  r'<!--[\s\S]*?-->|<!\[CDATA\[[\s\S]*?\]\]>|</?([a-zA-Z][\w:-]*)\b[^>]*?>',
);

List<String> _openStack(String html) {
  final stack = <String>[];
  for (final m in _kTagRe.allMatches(html)) {
    final raw = m.group(0)!;
    if (raw.startsWith('<!--') || raw.startsWith('<!')) continue;
    final name = (m.group(1) ?? '').toLowerCase();
    if (name.isEmpty || _kVoidTags.contains(name)) continue;
    if (raw.startsWith('</')) {
      for (var i = stack.length - 1; i >= 0; i--) {
        final popped = stack.removeAt(i);
        if (popped == name) break;
      }
    } else if (!raw.endsWith('/>')) {
      stack.add(name);
    }
  }
  return stack;
}

List<String> _splitPlainParagraphs(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const [];
  final blocks = trimmed
      .split(RegExp(r'\n\s*\n'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (blocks.length >= 2) return blocks;
  final sentences = trimmed
      .split(RegExp(r'(?<=[.!?…])\s+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (sentences.length >= 4) {
    return [
      sentences.take(2).join(' '),
      sentences.skip(2).join(' '),
    ];
  }
  return blocks.isEmpty ? [trimmed] : blocks;
}

/// Texte brut (et photos `[PHOTO:]` / markdown) avec un widget inséré après
/// le 2ᵉ paragraphe — même emplacement que la bannière du fil.
List<Widget> articlePlainContentBlocks(
  BuildContext context,
  String content, {
  required double fontSize,
  Widget? afterParagraphs,
  int paragraphs = 2,
}) {
  final style = articleDetailBodyStyle(fontSize);
  final widgets = <Widget>[];
  final imageRegex = RegExp(
    r'\[PHOTO:(.*?)\]|!\[.*?\]\((\\?.*?)\)',
    dotAll: true,
  );
  var textParas = 0;
  var bannerPlaced = false;

  void gap() {
    if (widgets.isNotEmpty) widgets.add(const SizedBox(height: 16));
  }

  void maybeBanner() {
    if (bannerPlaced || afterParagraphs == null || textParas < paragraphs) {
      return;
    }
    widgets.add(afterParagraphs);
    bannerPlaced = true;
  }

  void addText(String raw) {
    for (final para in _splitPlainParagraphs(raw)) {
      gap();
      widgets.add(Text(para, style: style));
      textParas++;
      maybeBanner();
    }
  }

  var start = 0;
  for (final match in imageRegex.allMatches(content)) {
    addText(content.substring(start, match.start));
    final rawUrl = (match.group(1) ?? match.group(2) ?? '').trim();
    final imageUrl = rawUrl.startsWith(r'\') ? rawUrl.substring(1) : rawUrl;
    if (imageUrl.isNotEmpty) {
      gap();
      widgets.add(
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: AspectRatio(
            aspectRatio: 16 / 10,
            child: ColoredBox(
              color: kArticlesIvory,
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                width: double.infinity,
                cacheWidth: articleImageCacheWidth(
                  context,
                  MediaQuery.sizeOf(context).width.clamp(0, 680),
                ),
                filterQuality: FilterQuality.low,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      );
    }
    start = match.end;
  }
  addText(content.substring(start));
  if (!bannerPlaced && afterParagraphs != null && widgets.isNotEmpty) {
    gap();
    widgets.add(afterParagraphs);
  }
  return widgets;
}

class ArticleReadingProgressBar extends StatelessWidget {
  final ValueListenable<double> progress;
  final Color trackColor;

  const ArticleReadingProgressBar({
    super.key,
    required this.progress,
    this.trackColor = const Color(0x66F4F0E6),
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<double>(
        valueListenable: progress,
        builder: (context, value, _) {
          return SizedBox(
            height: 3,
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0),
              minHeight: 3,
              backgroundColor: trackColor,
              color: kArticlesGreenBright,
            ),
          );
        },
      ),
    );
  }
}

class ArticleDetailMetaCard extends StatelessWidget {
  final ArticleModel article;
  final bool liked;
  final bool isFavorite;
  final bool showFavorite;
  final VoidCallback onReadingOptions;
  final VoidCallback? onLike;
  final VoidCallback? onFavorite;
  final VoidCallback? onEdit;
  final VoidCallback? onOpenVideo;

  const ArticleDetailMetaCard({
    super.key,
    required this.article,
    required this.liked,
    required this.onReadingOptions,
    this.isFavorite = false,
    this.showFavorite = true,
    this.onLike,
    this.onFavorite,
    this.onEdit,
    this.onOpenVideo,
  });

  String get _likeLabel {
    final n = article.likesCount;
    if (n <= 0) return 'J’aime';
    if (n == 1) return '1 j’aime';
    return '$n j’aime';
  }

  @override
  Widget build(BuildContext context) {
    final author = (article.authorName ?? '').trim().isEmpty
        ? 'Rédaction DVCR'
        : article.authorName!.trim();
    final minutes = article.estimatedReadingMinutes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (article.displayCategoryLabel.isNotEmpty) ...[
          ArticleCategoryTag(article: article),
          const SizedBox(height: 10),
        ],
        Text(
          article.title.toUpperCase(),
          style: GoogleFonts.barlowCondensed(
            fontSize: 32,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF0A1C18),
            height: 0.96,
            letterSpacing: 0.15,
          ),
        ),
        if (article.hasTeaser) ...[
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(left: BorderSide(color: kArticlesGold, width: 2)),
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
              child: Text(
                article.teaser,
                style: GoogleFonts.inter(
                  fontSize: 16.5,
                  height: 1.45,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF24302C),
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text.rich(
          TextSpan(
            style: GoogleFonts.inter(
              fontSize: 12.5,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: kArticlesMuted,
            ),
            children: [
              TextSpan(
                text: author,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: kArticlesGreen,
                ),
              ),
              TextSpan(
                text:
                    '   ·   ${_formatFullDate(article.date)}   ·   $minutes min',
              ),
            ],
          ),
        ),
        if (article.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            article.tags.take(6).map((t) => '# $t').join('    '),
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
              color: kArticlesMuted,
            ),
          ),
        ],
        const SizedBox(height: 14),
        const DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: kArticlesBorder)),
          ),
          child: SizedBox(width: double.infinity, height: 1),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Wrap(
                spacing: 2,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _DetailAction(
                    icon: liked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    label: _likeLabel,
                    color: liked ? kArticlesRed : kArticlesGreenDeep,
                    onTap: onLike,
                  ),
                  _DetailAction(
                    icon: Icons.text_fields_rounded,
                    label: 'Lecture',
                    color: kArticlesGreenDeep,
                    onTap: onReadingOptions,
                  ),
                  if ((article.videoUrl ?? '').isNotEmpty)
                    _DetailAction(
                      icon: Icons.play_circle_outline_rounded,
                      label: 'Vidéo',
                      color: kArticlesGreenDeep,
                      onTap: onOpenVideo,
                    ),
                  if (showFavorite)
                    _DetailAction(
                      icon: isFavorite
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      label: 'Favori',
                      color: isFavorite ? kArticlesGold : kArticlesGreenDeep,
                      onTap: onFavorite,
                    ),
                  if (onEdit != null)
                    _DetailAction(
                      icon: Icons.edit_outlined,
                      label: 'Modifier',
                      color: kArticlesGreenDeep,
                      onTap: onEdit,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${article.viewsCount} vues',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: kArticlesMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class ArticleContentCard extends StatelessWidget {
  final List<Widget> children;

  const ArticleContentCard({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

class ArticleDetailShareBar extends StatelessWidget {
  final VoidCallback onShare;
  final VoidCallback? onOpenSite;

  const ArticleDetailShareBar({
    super.key,
    required this.onShare,
    this.onOpenSite,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: kArticlesBorder)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            _ShareBarButton(
              icon: Icons.ios_share_rounded,
              label: 'Partager',
              onTap: onShare,
            ),
            if (onOpenSite != null) ...[
              const SizedBox(width: 8),
              _ShareBarButton(
                icon: Icons.open_in_new_rounded,
                label: 'Ouvrir sur dvcr.fr',
                onTap: onOpenSite!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShareBarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ShareBarButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: kArticlesGreenDeep),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: kArticlesGreenDeep,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ArticleDetailSectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const ArticleDetailSectionTitle({
    super.key,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: GoogleFonts.barlowCondensed(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: kArticlesText,
            letterSpacing: 0.8,
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 10), trailing!],
      ],
    );
  }
}

class ArticleDetailEmptyPanel extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const ArticleDetailEmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: kArticlesCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: kArticlesBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: kArticlesIvory,
              shape: BoxShape.circle,
              border: Border.all(color: kArticlesBorder),
            ),
            child: Icon(icon, color: kArticlesGreenDeep, size: 26),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.barlowCondensed(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: kArticlesText,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: kArticlesMuted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class ArticleGalleryStrip extends StatelessWidget {
  final List<String> urls;

  const ArticleGalleryStrip({super.key, required this.urls});

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ArticleDetailSectionTitle(title: 'Galerie'),
        const SizedBox(height: 12),
        SizedBox(
          height: 148,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: urls.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, i) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(
                  urls[i],
                  width: 210,
                  height: 148,
                  fit: BoxFit.cover,
                  cacheWidth: articleImageCacheWidth(context, 210),
                  filterQuality: FilterQuality.low,
                  errorBuilder: (_, __, ___) => const SizedBox(width: 210),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class ArticleVideoLink extends StatelessWidget {
  final String url;
  final Future<void> Function(String url) onOpen;

  const ArticleVideoLink({
    super.key,
    required this.url,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Material(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: () => onOpen(url),
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: kArticlesBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: kArticlesGreenDeep,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: kArticlesGold,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'VOIR LA VIDÉO',
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                            color: kArticlesGreenDeep,
                          ),
                        ),
                        Text(
                          'Liée à cet article',
                          style: GoogleFonts.inter(
                            fontSize: 11.5,
                            color: kArticlesMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.open_in_new_rounded,
                    size: 16,
                    color: kArticlesMuted,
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

class _DetailAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _DetailAction({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatFullDate(DateTime d) {
  const months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

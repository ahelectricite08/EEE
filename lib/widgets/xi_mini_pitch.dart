import 'package:flutter/material.dart';

import '../features/prono/presentation/theme/prono_theme.dart';
import '../features/prono/presentation/theme/prono_type.dart';
import '../models/sedan_squad.dart';
import '../utils/player_name_normalize.dart';
import 'dvcr_network_image.dart';

/// Place un XI dans un 1-4-3-3 (GB / DEF / MIL / ATT).
List<SedanSquadPlayer?> xiFormationSlots(List<SedanSquadPlayer> picked) {
  if (picked.isEmpty) return const [];

  const caps = {'GB': 1, 'DEF': 4, 'MIL': 3, 'ATT': 3};
  final buckets = <String, List<SedanSquadPlayer>>{
    for (final k in SedanSquadPositions.order) k: [],
  };
  final leftover = <SedanSquadPlayer>[];
  for (final p in picked) {
    final key = SedanSquadPositions.normalize(p.position);
    if (buckets.containsKey(key) && buckets[key]!.length < caps[key]!) {
      buckets[key]!.add(p);
    } else {
      leftover.add(p);
    }
  }
  for (final p in leftover) {
    var placed = false;
    for (final k in SedanSquadPositions.order) {
      if (buckets[k]!.length < caps[k]!) {
        buckets[k]!.add(p);
        placed = true;
        break;
      }
    }
    if (!placed) break;
  }

  T? at<T>(List<T> list, int i) => i < list.length ? list[i] : null;
  return [
    ...List<SedanSquadPlayer?>.generate(1, (i) => at(buckets['GB']!, i)),
    ...List<SedanSquadPlayer?>.generate(4, (i) => at(buckets['DEF']!, i)),
    ...List<SedanSquadPlayer?>.generate(3, (i) => at(buckets['MIL']!, i)),
    ...List<SedanSquadPlayer?>.generate(3, (i) => at(buckets['ATT']!, i)),
  ];
}

/// Fond studio des portraits cs-sedan (vert CSSA / `homeGreen`).
///
/// Derrière la photo dans le disque : les coins du cadre carré baked-in se
/// fondent au lieu de laisser voir le papier ivoire du cercle.
const Color kSedanPortraitStudioFill = Color(0xFF0A4438);

/// Zoom portrait pour sortir le matte carré (~15–20 % des bords).
/// Complété par [kSedanPortraitStudioFill] — pas besoin d’un crop extrême.
const double kSedanPortraitCropZoom = 1.22;

/// Cadre portrait : club (filet vert) ou podium métallique héritage DVCR.
enum SedanPlayerFrameStyle {
  /// Anneau club (vert / sélection / verdict) — XI, listes.
  club,

  /// Filet or soft métallique — portraits premium hors podium.
  prestige,

  /// Homme du match / rang 1.
  gold,

  /// Rang 2.
  silver,

  /// Rang 3.
  bronze,
}

/// Disque joueur journal : papier ivoire, anneau, photo clipée.
///
/// Pas d’aplat vert (maillot CSSA + disque vert = illisible). Numéro / initiale
/// si l’admin n’a pas mis de `photoUrl`. Cadres [SedanPlayerFrameStyle] or /
/// argent / bronze = filet métallique subtil (pas chrome SaaS).
class SedanPlayerFace extends StatelessWidget {
  final SedanSquadPlayer? player;
  final double size;
  final Color? background;
  final Color? foreground;
  final Color? border;
  final double? borderWidth;
  final bool occupied;
  final bool selected;
  /// `true` = validé, `false` = pas validé, `null` = pas de verdict.
  final bool? validated;
  /// Podium / prestige ; ignore [border] sauf pour [SedanPlayerFrameStyle.club].
  final SedanPlayerFrameStyle frame;

  const SedanPlayerFace({
    super.key,
    required this.player,
    this.size = 28,
    this.background,
    this.foreground,
    this.border,
    this.borderWidth,
    this.occupied = true,
    this.selected = false,
    this.validated,
    this.frame = SedanPlayerFrameStyle.club,
  });

  static SedanPlayerFrameStyle frameForRank(int? rank) {
    return switch (rank) {
      1 => SedanPlayerFrameStyle.gold,
      2 => SedanPlayerFrameStyle.silver,
      3 => SedanPlayerFrameStyle.bronze,
      _ => SedanPlayerFrameStyle.prestige,
    };
  }

  static List<Color> _metalStops(SedanPlayerFrameStyle style) {
    return switch (style) {
      SedanPlayerFrameStyle.gold || SedanPlayerFrameStyle.prestige => const [
          Color(0xFFF6E7B0),
          Color(0xFFC8A436),
          Color(0xFF8A6A18),
          Color(0xFFE4D08A),
          Color(0xFFC8A436),
          Color(0xFFF6E7B0),
        ],
      SedanPlayerFrameStyle.silver => const [
          Color(0xFFF2EEE6),
          Color(0xFFB0AAA0),
          Color(0xFF6E6A62),
          Color(0xFFD8D3C8),
          Color(0xFF9A958B),
          Color(0xFFF2EEE6),
        ],
      SedanPlayerFrameStyle.bronze => const [
          Color(0xFFEBD0B0),
          Color(0xFFB07A4A),
          Color(0xFF7A4E2E),
          Color(0xFFD4A878),
          Color(0xFFB07A4A),
          Color(0xFFEBD0B0),
        ],
      SedanPlayerFrameStyle.club => const [],
    };
  }

  @override
  Widget build(BuildContext context) {
    final label = player?.number != null
        ? '${player!.number}'
        : (player != null && player!.name.trim().isNotEmpty
            ? player!.name.trim().substring(0, 1).toUpperCase()
            : '');
    final url = player?.photoUrl?.trim() ?? '';
    final showPhoto = player != null && player!.hasPhoto && url.isNotEmpty;

    final metallic = frame != SedanPlayerFrameStyle.club;
    final ringW = borderWidth ??
        (metallic
            ? (size >= 48 ? 2.75 : 2.25)
            : (selected ? 2.5 : (occupied ? 1.5 : 1.0)));
    final fill = background ?? PronoArenaTheme.surface;
    final ring = border ??
        (validated == true
            ? PronoArenaTheme.gold
            : validated == false
                ? PronoArenaTheme.red
                : selected
                    ? PronoArenaTheme.gold
                    : occupied
                        ? PronoArenaTheme.green
                        : PronoArenaTheme.hairline);
    final ink = foreground ??
        (occupied ? PronoArenaTheme.text : PronoArenaTheme.textMuted);

    Widget fallback() => Text(
          label,
          style: PronoType.kicker.copyWith(
            fontSize: size >= 48 ? 16 : (size >= 36 ? 13 : 11),
            letterSpacing: 0,
            color: ink,
          ),
        );

    // Portraits cs-sedan : cadre carré baked-in (~15–20 % des bords).
    // Fond studio CSSA + zoom modéré + ClipOval pour fondre / sortir le matte.
    final inner = (size - ringW * 2).clamp(8.0, size);
    final photoExtent = inner * kSedanPortraitCropZoom;
    Widget face() {
      final content = showPhoto
          ? ColoredBox(
              color: kSedanPortraitStudioFill,
              child: OverflowBox(
                maxWidth: photoExtent,
                maxHeight: photoExtent,
                alignment: Alignment.center,
                child: DvcrNetworkImage(
                  url,
                  fit: BoxFit.cover,
                  width: photoExtent,
                  height: photoExtent,
                  cacheWidth: dvcrImageCacheWidth(context, photoExtent),
                  errorBuilder: (_, __, ___) => Center(child: fallback()),
                  placeholder: Center(child: fallback()),
                ),
              ),
            )
          : Center(child: fallback());
      return ClipOval(
        clipBehavior: Clip.hardEdge,
        child: SizedBox(
          width: inner,
          height: inner,
          child: content,
        ),
      );
    }

    final disc = Container(
      width: size,
      height: size,
      decoration: metallic
          ? BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: _metalStops(frame)[1].withValues(alpha: 0.22),
                  blurRadius: size >= 48 ? 6 : 3,
                  offset: const Offset(0, 1),
                ),
              ],
            )
          : null,
      child: ClipOval(
        clipBehavior: Clip.hardEdge,
        child: metallic
            ? DecoratedBox(
                decoration: BoxDecoration(
                  gradient: SweepGradient(colors: _metalStops(frame)),
                ),
                child: Padding(
                  padding: EdgeInsets.all(ringW),
                  child: ColoredBox(
                    color: fill,
                    child: face(),
                  ),
                ),
              )
            : ColoredBox(
                color: fill,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: EdgeInsets.all(ringW),
                      child: face(),
                    ),
                    IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: ring, width: ringW),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          disc,
          if (validated != null)
            Positioned(
              right: -2,
              bottom: -2,
              child: _VerdictDot(validated: validated!),
            ),
        ],
      ),
    );
  }
}

class _VerdictDot extends StatelessWidget {
  final bool validated;

  const _VerdictDot({required this.validated});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: validated ? PronoArenaTheme.gold : PronoArenaTheme.red,
        border: Border.all(color: PronoArenaTheme.surface, width: 1),
      ),
      child: Icon(
        validated ? Icons.check_rounded : Icons.close_rounded,
        size: 8,
        color: PronoArenaTheme.onInk,
      ),
    );
  }
}

/// Petit onze 1-4-3-3 — portraits si l’admin a mis les photos.
class XiMiniPitch extends StatelessWidget {
  static const pitchAsset = 'assets/images/terrain.jpg';

  final List<SedanSquadPlayer?> players;
  final double faceSize;
  final String? caption;
  final String? kicker;
  final String? meta;
  /// Feuille officielle : liseré vert, fond papier club.
  final bool reference;
  final Set<String>? validatedPlayerIds;
  final Set<String>? validatedNames;
  final bool showVerdict;
  /// Officiel : tout le onze est la référence — or, jamais rouge.
  final bool verdictAllCorrect;

  const XiMiniPitch({
    super.key,
    required this.players,
    this.faceSize = 52,
    this.caption,
    this.kicker,
    this.meta,
    this.reference = false,
    this.validatedPlayerIds,
    this.validatedNames,
    this.showVerdict = false,
    this.verdictAllCorrect = false,
  });

  @override
  Widget build(BuildContext context) {
    final slots = List<SedanSquadPlayer?>.from(players);
    while (slots.length < 11) {
      slots.add(null);
    }

    bool? verdictFor(SedanSquadPlayer? p) {
      if (!showVerdict || p == null) return null;
      if (verdictAllCorrect) return true;
      if (p.id.isNotEmpty && (validatedPlayerIds?.contains(p.id) ?? false)) {
        return true;
      }
      final n = normalizePlayerName(p.name);
      if (n.isNotEmpty && (validatedNames?.contains(n) ?? false)) return true;
      return false;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const hPad = 6.0;
        const gap = 6.0;
        final innerW = constraints.maxWidth.isFinite
            ? constraints.maxWidth - hPad * 2
            : 320.0;
        final maxFour = ((innerW - gap * 3) / 4).floorToDouble();
        final size = faceSize < maxFour ? faceSize : maxFour.clamp(36.0, faceSize);

        Widget row(int start, int count) {
          return Row(
            children: [
              for (var i = 0; i < count; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                Expanded(
                  child: Center(
                    child: SedanPlayerFace(
                      player: slots[start + i],
                      size: size,
                      occupied: slots[start + i] != null,
                      validated: verdictFor(slots[start + i]),
                    ),
                  ),
                ),
              ],
            ],
          );
        }

        final titled = caption != null && caption!.isNotEmpty;
        return Container(
          decoration: BoxDecoration(
            color: reference
                ? const Color(0xFFF3F5F2)
                : PronoArenaTheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: reference
                  ? PronoArenaTheme.greenBright
                  : PronoArenaTheme.border,
              width: reference ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (titled)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              (kicker ?? (reference ? 'OFFICIEL' : 'XI'))
                                  .toUpperCase(),
                              style: PronoType.kicker.copyWith(
                                color: reference
                                    ? PronoArenaTheme.green
                                    : const Color(0xFF8C7018),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              caption!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PronoType.headline.copyWith(fontSize: 22),
                            ),
                          ],
                        ),
                      ),
                      if (meta != null && meta!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          meta!,
                          style: PronoType.kicker.copyWith(
                            color: PronoArenaTheme.green,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.vertical(
                  bottom: const Radius.circular(15),
                  top: titled ? Radius.zero : const Radius.circular(15),
                ),
                child: Stack(
                  children: [
                    const Positioned.fill(child: _XiPitchBackdrop()),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(hPad, 12, hPad, 14),
                      child: Column(
                        children: [
                          row(0, 1),
                          const SizedBox(height: 12),
                          row(1, 4),
                          const SizedBox(height: 12),
                          row(5, 3),
                          const SizedBox(height: 12),
                          row(8, 3),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Pelouse + filets — `terrain.jpg` si dispo, sinon bandes peintes.
class _XiPitchBackdrop extends StatelessWidget {
  const _XiPitchBackdrop();

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(painter: _PitchLinesPainter());
  }
}

class _PitchLinesPainter extends CustomPainter {
  const _PitchLinesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stripe = Paint()..style = PaintingStyle.fill;
    const a = Color(0xFFE4F0E8);
    const b = Color(0xFFF3F7F4);
    const bands = 6;
    for (var i = 0; i < bands; i++) {
      stripe.color = i.isEven ? a : b;
      canvas.drawRect(
        Rect.fromLTWH(0, size.height * i / bands, size.width, size.height / bands),
        stripe,
      );
    }
    final line = Paint()
      ..color = const Color(0x55167A5F)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRect(Rect.fromLTWH(4, 4, size.width - 8, size.height - 8), line);
    canvas.drawLine(
      Offset(4, size.height / 2),
      Offset(size.width - 4, size.height / 2),
      line,
    );
    canvas.drawCircle(Offset(size.width / 2, size.height / 2), 14, line);
    canvas.drawRect(
      Rect.fromLTWH(size.width * 0.22, 4, size.width * 0.56, size.height * 0.18),
      line,
    );
    canvas.drawRect(
      Rect.fromLTWH(
        size.width * 0.22,
        size.height * 0.82,
        size.width * 0.56,
        size.height * 0.18 - 4,
      ),
      line,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

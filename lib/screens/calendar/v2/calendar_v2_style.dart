import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../features/home/domain/home_calendar_event.dart';
import '../../../features/home/presentation/widgets/home_palette.dart';
import '../../../widgets/dvcr_wordmark_tab.dart';
import '../theme/calendar_theme.dart';
import 'calendar_v2_logic.dart';

/// Couleurs de catégorie — palette DVCR (vert, or, bordeaux, ardoise), jamais
/// de néon. Les catégories d’événements gardent la couleur choisie en admin.
abstract final class CalendarV2Palette {
  static const Color r1 = CalendarTheme.green;
  static const Color r2 = CalendarTheme.goldDeep;
  /// Onglet / filet Coupes — même bleu que les bâtons (`homeCupBlue`).
  static const Color coupe = homeCupBlue;
  /// Coupe sur le bâton mois — partagé avec Accueil.
  static const Color coupeMark = homeCupBlue;
  static const Color amical = Color(0xFF5E6662);
  static const Color autre = CalendarTheme.ink;
  static const Color live = CalendarTheme.red;
  /// Matchs hors équipe suivie (bâton mois).
  static const Color otherTeam = CalendarTheme.red;
}

/// Bâton d’une case mois : favori vert, autres rouge, coupe bleu foncé.
Color calendarMatchMarkColor({
  required bool isCup,
  required bool isFavorite,
  required Color fallback,
}) {
  if (isCup) return CalendarV2Palette.coupeMark;
  if (isFavorite) return CalendarTheme.green;
  return CalendarV2Palette.otherTeam;
}

Color calendarCategoryColor(String key, List<CalendarCategory> categories) {
  switch (key) {
    case CalendarCat.tous:
      return CalendarTheme.ink;
    case CalendarCat.favoris:
      return CalendarTheme.gold;
    case CalendarCat.r1:
      return CalendarV2Palette.r1;
    case CalendarCat.r2:
      return CalendarV2Palette.r2;
    case CalendarCat.amical:
      return CalendarV2Palette.amical;
    case CalendarCat.autre:
      return CalendarV2Palette.autre;
    case CalendarCat.coupe:
      // Toujours bleu coupe — ignore une ancienne couleur admin rouge/bleu ambiguë.
      return CalendarV2Palette.coupe;
  }
  return Color(calendarCategoryFor(key, categories).argb);
}

String calendarCategoryLabel(String key, List<CalendarCategory> categories) {
  switch (key) {
    case CalendarCat.tous:
      return 'TOUS';
    case CalendarCat.favoris:
      return 'Favoris';
    case CalendarCat.r1:
      return 'RÉGIONAL 1';
    case CalendarCat.r2:
      return 'RÉGIONAL 2';
    case CalendarCat.coupe:
      return 'COUPES';
    case CalendarCat.amical:
      return 'AMICAUX';
    case CalendarCat.autre:
      return 'AUTRES';
  }
  return calendarCategoryFor(key, categories).label.toUpperCase();
}

IconData calendarCategoryIcon(String key) {
  switch (key) {
    case CalendarCat.r1:
    case CalendarCat.r2:
    case CalendarCat.amical:
    case CalendarCat.autre:
      return Icons.sports_soccer_rounded;
    case CalendarCat.coupe:
      return Icons.emoji_events_rounded;
    case 'emission':
      return Icons.live_tv_rounded;
    case 'dvcr_fc':
      return Icons.shield_rounded;
  }
  return Icons.event_rounded;
}

/// Onglet « logo » : même grammaire que les onglets de la page DVCR TV.
DvcrWordmarkSkin calendarTabSkin(
  String key,
  List<CalendarCategory> categories,
) {
  final color = calendarCategoryColor(key, categories);
  final label = calendarCategoryLabel(key, categories);
  switch (key) {
    case CalendarCat.tous:
      return DvcrWordmarkSkin(
        color: CalendarTheme.ink,
        label: label,
        style: DvcrWordmarkSkin.barlow(19, FontWeight.w900, 1.2),
      );
    case CalendarCat.favoris:
      return DvcrWordmarkSkin(
        color: CalendarTheme.ink,
        label: label,
        icon: Icons.star_rounded,
        iconColor: CalendarTheme.gold,
        skew: -0.2,
        style: DvcrWordmarkSkin.barlow(18, FontWeight.w800, 0.2),
      );
    case CalendarCat.r1:
      return DvcrWordmarkSkin(
        color: color,
        label: label,
        skew: -0.22,
        style: DvcrWordmarkSkin.barlow(19, FontWeight.w900, -0.1),
      );
    case CalendarCat.r2:
      return DvcrWordmarkSkin(
        color: color,
        label: label,
        style: DvcrWordmarkSkin.barlow(16, FontWeight.w700, 2.0),
      );
    case CalendarCat.coupe:
      return DvcrWordmarkSkin(
        color: color,
        label: label,
        icon: Icons.emoji_events_rounded,
        style: DvcrWordmarkSkin.barlow(18, FontWeight.w800, 0.8),
      );
    case CalendarCat.amical:
    case CalendarCat.autre:
      return DvcrWordmarkSkin(
        color: color,
        label: label,
        style: DvcrWordmarkSkin.inter(12.5, FontWeight.w800, 1.6),
      );
    case 'emission':
      return DvcrWordmarkSkin(
        color: color,
        label: label,
        icon: Icons.live_tv_rounded,
        skew: -0.15,
        style: DvcrWordmarkSkin.barlow(18, FontWeight.w800, 0.8),
      );
    case 'dvcr_fc':
      return DvcrWordmarkSkin(
        color: color,
        label: label,
        icon: Icons.shield_rounded,
        skew: -0.22,
        style: DvcrWordmarkSkin.barlow(19, FontWeight.w900, 0.4),
      );
  }
  return DvcrWordmarkSkin(
    color: color,
    label: label,
    icon: Icons.event_rounded,
    style: DvcrWordmarkSkin.barlow(17, FontWeight.w800, 0.3),
  );
}

/// Voix V2 — Barlow Condensed pour l’affiche, Inter pour les infos.
abstract final class CalendarV2Type {
  /// Même filet que l’en-tête Actus (`articles_feed_view.dart`).
  static final TextStyle brandEyebrow = GoogleFonts.inter(
    fontSize: 9.5,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.6,
    height: 1.1,
    color: CalendarTheme.greenBright,
  );

  /// Grand titre, jumelle de « LES ACTUS ».
  static final TextStyle brandTitle = GoogleFonts.barlowCondensed(
    fontSize: 30,
    fontWeight: FontWeight.w900,
    height: 1,
    letterSpacing: 0.2,
    color: CalendarTheme.ink,
  );

  static final TextStyle masthead = GoogleFonts.barlowCondensed(
    fontSize: 34,
    fontWeight: FontWeight.w900,
    height: 0.95,
    letterSpacing: 0.2,
    color: CalendarTheme.ink,
  );

  static final TextStyle monthTitle = GoogleFonts.barlowCondensed(
    fontSize: 28,
    fontWeight: FontWeight.w900,
    height: 1,
    letterSpacing: 0.1,
    color: CalendarTheme.ink,
  );

  static final TextStyle bigClock = GoogleFonts.barlowCondensed(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    height: 0.95,
    letterSpacing: -0.4,
    color: CalendarTheme.ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  static final TextStyle opponent = GoogleFonts.barlowCondensed(
    fontSize: 22,
    fontWeight: FontWeight.w900,
    height: 1,
    letterSpacing: 0.1,
    color: CalendarTheme.ink,
  );

  static final TextStyle kicker = GoogleFonts.inter(
    fontSize: 10,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.5,
    height: 1.1,
    color: CalendarTheme.textMuted,
  );

  static final TextStyle dayHeader = GoogleFonts.inter(
    fontSize: 11,
    fontWeight: FontWeight.w800,
    letterSpacing: 1.6,
    height: 1.1,
    color: CalendarTheme.textMuted,
  );

  static final TextStyle action = GoogleFonts.barlowCondensed(
    fontSize: 15,
    fontWeight: FontWeight.w800,
    letterSpacing: 0.6,
    height: 1,
    color: CalendarTheme.ink,
  );

  static TextStyle subTab(bool selected) => GoogleFonts.barlowCondensed(
        fontSize: 17,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
        letterSpacing: 0.3,
        height: 1,
        color: selected ? CalendarTheme.ink : CalendarTheme.textSoft,
      );
}

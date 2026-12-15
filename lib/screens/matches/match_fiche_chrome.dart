import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/home/domain/home_affiche.dart';
import '../../models/match_model.dart';
import '../../services/live_state_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/dvcr_match_card.dart';
import '../../widgets/dvcr_wordmark_tab.dart';
import '../../widgets/youtube_logo.dart';
import 'match_detail_theme.dart';
import 'match_detail_type.dart';
import 'match_detail_ui.dart';
import 'match_fiche_logic.dart';

typedef FicheCrestBuilder = Widget Function(
  String team,
  String? url,
  double size,
);

const Color _goldDeep = Color(0xFF8A6A18);

DvcrWordmarkSkin ficheTabSkin(FicheTabId id) => switch (id) {
      FicheTabId.resume => DvcrWordmarkSkin(
          color: MatchDetailTheme.green,
          label: 'RÉSUMÉ',
          skew: -0.2,
          style: DvcrWordmarkSkin.barlow(18, FontWeight.w900, 0.4),
        ),
      FicheTabId.composition => DvcrWordmarkSkin(
          color: MatchDetailTheme.ink,
          label: 'COMPOSITION',
          icon: Icons.groups_rounded,
          style: DvcrWordmarkSkin.barlow(16, FontWeight.w800, 0.2),
        ),
      FicheTabId.stats => DvcrWordmarkSkin(
          color: _goldDeep,
          label: 'STATS',
          icon: Icons.bar_chart_rounded,
          style: DvcrWordmarkSkin.barlow(16, FontWeight.w800, 0.6),
        ),
      FicheTabId.prochain => DvcrWordmarkSkin(
          color: MatchDetailTheme.red,
          label: 'PROCHAIN',
          skew: -0.16,
          style: DvcrWordmarkSkin.barlow(16, FontWeight.w800, 0.3),
        ),
    };

class FicheBrandEyebrow extends StatelessWidget {
  const FicheBrandEyebrow({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MatchDetailTheme.gutter,
        14,
        MatchDetailTheme.gutter,
        2,
      ),
      child: Text(
        'DRAPEAU VERT CARTON ROUGE',
        style: GoogleFonts.inter(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.6,
          height: 1.1,
          color: MatchDetailTheme.greenBright,
        ),
      ),
    );
  }
}

class FicheTabStrip extends StatelessWidget {
  final List<FicheTabId> tabs;
  final int selected;
  final ValueChanged<int> onSelected;

  const FicheTabStrip({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: MatchDetailTheme.scaffold,
      child: DvcrWordmarkTabStrip(
        skins: [for (final tab in tabs) ficheTabSkin(tab)],
        selected: selected,
        onSelected: onSelected,
        gutter: MatchDetailTheme.gutter,
        height: 52,
      ),
    );
  }
}

class FicheStatusChip extends StatelessWidget {
  final String label;
  final FichePhase phase;
  final bool onPhoto;

  const FicheStatusChip({
    super.key,
    required this.label,
    required this.phase,
    this.onPhoto = true,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    switch (phase) {
      case FichePhase.live:
        bg = MatchDetailTheme.red;
        fg = Colors.white;
      case FichePhase.done:
        bg = onPhoto ? Colors.white.withValues(alpha: 0.16) : MatchDetailTheme.ink;
        fg = Colors.white;
      case FichePhase.upcoming:
        bg = MatchDetailTheme.green;
        fg = Colors.white;
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
        border: phase == FichePhase.done && onPhoto
            ? Border.all(color: Colors.white.withValues(alpha: 0.45))
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.05,
            height: 1,
            color: fg,
          ),
        ),
      ),
    );
  }
}

/// Écussons, grande heure ou score, pastille de statut.
class FicheHeroLockup extends StatelessWidget {
  final String team1;
  final String team2;
  final String? logo1;
  final String? logo2;
  final String hour;
  final String? score;
  final String chip;
  final FichePhase phase;
  final String? caption;
  final String? scoreGapNote;
  final bool onPhoto;
  final FicheCrestBuilder? crest;
  final double crestSize;

  const FicheHeroLockup({
    super.key,
    required this.team1,
    required this.team2,
    required this.hour,
    required this.chip,
    required this.phase,
    this.logo1,
    this.logo2,
    this.score,
    this.caption,
    this.scoreGapNote,
    this.onPhoto = true,
    this.crest,
    this.crestSize = 56,
  });

  @override
  Widget build(BuildContext context) {
    final ink = onPhoto ? Colors.white : MatchDetailTheme.ink;
    final muted = onPhoto
        ? Colors.white.withValues(alpha: 0.78)
        : MatchDetailTheme.textMuted;
    final figure = score ?? hour;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _ClubColumn(
                name: team1,
                logo: logo1,
                alignEnd: false,
                ink: ink,
                crestSize: crestSize,
                crest: crest,
              ),
            ),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        figure,
                        style: GoogleFonts.barlowCondensed(
                          fontSize: score == null ? 54 : 58,
                          fontWeight: FontWeight.w900,
                          height: 0.9,
                          letterSpacing: -0.8,
                          color: ink,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 8),
                      FicheStatusChip(
                        label: chip,
                        phase: phase,
                        onPhoto: onPhoto,
                      ),
                      if (scoreGapNote != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          scoreGapNote!,
                          style: MatchDetailType.meta.copyWith(color: muted),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: _ClubColumn(
                name: team2,
                logo: logo2,
                alignEnd: true,
                ink: ink,
                crestSize: crestSize,
                crest: crest,
              ),
            ),
          ],
        ),
        if (caption != null) ...[
          const SizedBox(height: 8),
          Text(
            caption!,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: MatchDetailType.meta.copyWith(color: muted),
          ),
        ],
      ],
    );
  }
}

class _ClubColumn extends StatelessWidget {
  final String name;
  final String? logo;
  final bool alignEnd;
  final Color ink;
  final double crestSize;
  final FicheCrestBuilder? crest;

  const _ClubColumn({
    required this.name,
    required this.logo,
    required this.alignEnd,
    required this.ink,
    required this.crestSize,
    required this.crest,
  });

  @override
  Widget build(BuildContext context) {
    final badge = crest?.call(name, logo, crestSize) ??
        DvcrClubCrest(url: logo, teamName: name, size: crestSize);
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: badge,
        ),
        const SizedBox(height: 8),
        Text(
          name.toUpperCase(),
          textAlign: alignEnd ? TextAlign.right : TextAlign.left,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.barlowCondensed(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            height: 1.02,
            letterSpacing: 0.15,
            color: ink,
          ),
        ),
      ],
    );
  }
}

class FicheTextAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const FicheTextAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: GoogleFonts.barlowCondensed(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  height: 1,
                  letterSpacing: 0.1,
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

/// Carte résumé : lignes, télé, YouTube, prono / compo / rappel, trajets.
class FicheResumePanel extends StatelessWidget {
  final MatchModel match;
  final DateTime now;
  final bool pronoHubOpen;
  final LiveHubState liveHub;
  final VoidCallback? onProno;
  final VoidCallback? onCompo;
  final VoidCallback? onRappel;
  final VoidCallback? onWatch;
  final VoidCallback? onGo;
  final VoidCallback? onCalendar;
  final List<Widget> extras;

  const FicheResumePanel({
    super.key,
    required this.match,
    required this.now,
    this.pronoHubOpen = true,
    this.liveHub = LiveHubState.empty,
    this.onProno,
    this.onCompo,
    this.onRappel,
    this.onWatch,
    this.onGo,
    this.onCalendar,
    this.extras = const [],
  });

  @override
  Widget build(BuildContext context) {
    final phase = fichePhase(
      status: match.status,
      kickoff: match.date,
      now: now,
    );
    final shortcuts = ficheShortcuts(
      match,
      now: now,
      pronoHubOpen: pronoHubOpen,
      hub: liveHub,
    );
    final tone = dvcrCompetitionColor(homeCompetitionTone(match));
    final lieu = (match.lieu ?? '').trim();
    final ville = (match.ville ?? match.city ?? '').trim();
    final adresse = (match.adresse ?? '').trim();
    final competition = match.competition.trim().isEmpty
        ? 'Match'
        : match.competition.trim();
    final score = ficheScoreLabel(
      status: match.status,
      score1: match.score1,
      score2: match.score2,
      earlyPublish: match.earlyPublish,
      kickoff: match.date,
      now: now,
    );
    final watch = ficheHasWatchLink(match);
    final rows = <(String, String, Color?)>[
      ('Compétition', competition, tone),
      ('Statut', ficheStatusRow(phase), _statusColor(phase)),
      if (score != null) ('Score', score, MatchDetailTheme.green),
      if (lieu.isNotEmpty) ('Lieu', lieu, null),
      if (ville.isNotEmpty) ('Ville', ville, null),
      if (adresse.isNotEmpty) ('Adresse', adresse, null),
    ];

    return DecoratedBox(
      decoration: MatchDetailTheme.paper(sedan: shortcuts.rappel || _sedan(match)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 3, color: tone),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, color: MatchDetailTheme.hairline),
            _InfoRow(rows[i].$1, rows[i].$2, valueColor: rows[i].$3),
          ],
          if (watch) ...[
            const FicheTelevisionCaption(onAir: true),
            _WatchRow(onTap: onWatch),
          ],
          ...extras,
          if (shortcuts.rappel || shortcuts.prono || shortcuts.compo) ...[
            const Divider(height: 1, color: MatchDetailTheme.hairline),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Wrap(
                spacing: 16,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (shortcuts.rappel)
                    FicheTextAction(
                      icon: Icons.notifications_none_rounded,
                      label: 'Rappel',
                      color: MatchDetailTheme.ink,
                      onTap: onRappel,
                    ),
                  if (shortcuts.prono)
                    FicheTextAction(
                      icon: Icons.sports_soccer_rounded,
                      label: shortcuts.pronoLabel,
                      color: shortcuts.pronoEnabled
                          ? _goldDeep
                          : MatchDetailTheme.textMuted,
                      // Trop tôt : tap → toast papier « Prono dans X ».
                      onTap: onProno,
                    ),
                  if (shortcuts.compo)
                    FicheTextAction(
                      icon: Icons.groups_rounded,
                      label: shortcuts.compoLabel,
                      color: shortcuts.compoEnabled
                          ? MatchDetailTheme.ink
                          : MatchDetailTheme.textMuted,
                      // Trop tôt : tap → toast papier « Compo dans X ».
                      onTap: onCompo,
                    ),
                ],
              ),
            ),
          ],
          if (onGo != null || onCalendar != null) ...[
            const Divider(height: 1, color: MatchDetailTheme.hairline),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onGo != null)
                    _TripButton(
                      label: 'Y aller',
                      icon: Icons.near_me_rounded,
                      filled: true,
                      onTap: onGo!,
                    ),
                  if (onGo != null && onCalendar != null)
                    const SizedBox(height: 8),
                  if (onCalendar != null)
                    _TripButton(
                      label: 'Ajouter au calendrier',
                      icon: Icons.event_outlined,
                      filled: false,
                      onTap: onCalendar!,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  static bool _sedan(MatchModel match) {
    final a = match.team1.toUpperCase();
    final b = match.team2.toUpperCase();
    return a.contains('SEDAN') ||
        a.contains('CSSA') ||
        b.contains('SEDAN') ||
        b.contains('CSSA');
  }

  static Color _statusColor(FichePhase phase) => switch (phase) {
        FichePhase.live => MatchDetailTheme.red,
        FichePhase.done => MatchDetailTheme.textMuted,
        FichePhase.upcoming => MatchDetailTheme.green,
      };
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow(this.label, this.value, {this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: MatchDetailTheme.textMuted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.barlowCondensed(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                height: 1.05,
                letterSpacing: 0.2,
                color: valueColor ?? MatchDetailTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WatchRow extends StatelessWidget {
  final VoidCallback? onTap;

  const _WatchRow({this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: MatchDetailTheme.scaffold,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MatchDetailTheme.green),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  const YoutubeLogo(height: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'REGARDER',
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            height: 1,
                            letterSpacing: 0.6,
                            color: MatchDetailTheme.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Sur YouTube',
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: MatchDetailTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: MatchDetailTheme.textMuted,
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

class _TripButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool filled;
  final VoidCallback onTap;

  const _TripButton({
    required this.label,
    required this.icon,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : MatchDetailTheme.green;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: filled ? MatchDetailTheme.green : MatchDetailTheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(4),
          side: BorderSide(
            color: filled ? MatchDetailTheme.green : MatchDetailTheme.green,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 8),
                Text(
                  label.toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rang, forme et bilan déjà portés par la fiche. Rien n’est calculé ici.
class FicheFaceAFace extends StatelessWidget {
  final MatchModel match;

  const FicheFaceAFace({super.key, required this.match});

  @override
  Widget build(BuildContext context) {
    if (!ficheHasFaceAFace(match)) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: MatchDetailTheme.paper(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const MatchDetailSectionHeader(title: 'Face à face'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _Side(
                  team: match.team1,
                  rank: match.rank1,
                  form: match.form1,
                  wdl: match.wdl1,
                  alignEnd: false,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Side(
                  team: match.team2,
                  rank: match.rank2,
                  form: match.form2,
                  wdl: match.wdl2,
                  alignEnd: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Side extends StatelessWidget {
  final String team;
  final String? rank;
  final String? form;
  final String? wdl;
  final bool alignEnd;

  const _Side({
    required this.team,
    required this.rank,
    required this.form,
    required this.wdl,
    required this.alignEnd,
  });

  @override
  Widget build(BuildContext context) {
    final align = alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final rankLabel = _rank(rank);
    final formLabel = (form ?? '').trim().toUpperCase();
    final record = (wdl ?? '').trim();
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          team.toUpperCase(),
          textAlign: alignEnd ? TextAlign.right : TextAlign.left,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.barlowCondensed(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            height: 1.05,
            color: MatchDetailTheme.ink,
          ),
        ),
        if (rankLabel != null) ...[
          const SizedBox(height: 4),
          Text(
            rankLabel,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: MatchDetailTheme.textMuted,
            ),
          ),
        ],
        if (formLabel.isNotEmpty) ...[
          const SizedBox(height: 6),
          _FormStrip(form: formLabel, alignEnd: alignEnd),
        ],
        if (record.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            record,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: MatchDetailTheme.text,
            ),
          ),
        ],
      ],
    );
  }

  static String? _rank(String? raw) {
    final t = (raw ?? '').trim();
    if (t.isEmpty) return null;
    final n = int.tryParse(t);
    if (n == null) return t;
    return '$nᵉ au classement';
  }
}

class _FormStrip extends StatelessWidget {
  final String form;
  final bool alignEnd;

  const _FormStrip({required this.form, required this.alignEnd});

  @override
  Widget build(BuildContext context) {
    final letters = form.split('');
    return Wrap(
      alignment: alignEnd ? WrapAlignment.end : WrapAlignment.start,
      spacing: 3,
      runSpacing: 3,
      children: [
        for (final letter in letters)
          Container(
            width: 16,
            height: 16,
            alignment: Alignment.center,
            color: _fill(letter),
            child: Text(
              letter,
              style: GoogleFonts.barlowCondensed(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                height: 1,
                color: Colors.white,
              ),
            ),
          ),
      ],
    );
  }

  static Color _fill(String letter) => switch (letter) {
        'W' || 'V' => MatchDetailTheme.green,
        'D' || 'N' => _goldDeep,
        'L' => MatchDetailTheme.red,
        _ => MatchDetailTheme.ink,
      };
}

/// Titre « C’est à la télé » — sans antenne, sans autres réseaux.
class FicheTelevisionCaption extends StatelessWidget {
  final bool onAir;
  final String brand;

  const FicheTelevisionCaption({
    super.key,
    required this.onAir,
    this.brand = 'Drapeau Vert Carton Rouge',
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        children: [
          Text(
            onAir ? 'C’EST À LA TÉLÉ !' : 'PAS À LA TÉLÉ',
            textAlign: TextAlign.center,
            style: GoogleFonts.barlowCondensed(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              height: 1,
              letterSpacing: 0.8,
              color: MatchDetailTheme.green,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            onAir ? brand : 'Écoute la radio DVCR',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: MatchDetailTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Étoile favori : or club quand le match est suivi.
Color ficheFavoriteColor({required bool active, required bool onPhoto}) {
  if (active) return AppColors.gold;
  return onPhoto ? Colors.white70 : MatchDetailTheme.textMuted;
}

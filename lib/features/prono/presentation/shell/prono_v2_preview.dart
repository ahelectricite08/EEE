import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../features/home/presentation/widgets/home_palette.dart';
import '../theme/prono_theme.dart';
import '../../../../models/sedan_squad.dart';
import '../../../../widgets/xi_mini_pitch.dart';
import '../widgets/prono_page_header.dart';
import '../widgets/prono_predict_stage.dart';
import '../widgets/prono_ui.dart';
import 'prono_v2_chrome.dart';

/// Aperçu statique des onglets Pronos et de la compo XI (aucun réseau).
class PronoV2Preview extends StatelessWidget {
  final int tab;

  const PronoV2Preview({super.key, required this.tab});

  @override
  Widget build(BuildContext context) {
    if (tab == 3) return const _CompoPreview();
    if (tab == 6) return const _PelotonPreview();
    if (tab == 11) return const _PronosticPreview();
    if (tab == 15) return const _XiComparePreview();
    if (tab >= 7) return _SubpagePreview(kind: tab);
    final frame = switch (tab) {
      1 => 1,
      2 => 2,
      4 => 3,
      5 => 4,
      _ => 0,
    };
    return ColoredBox(
      color: homeBg,
      child: PronoV2Frame(
        index: frame,
        onChanged: (_) {},
        body: switch (tab) {
          1 => const _MatchesPreview(),
          2 => const _ProgressPreview(),
          4 => const _MesPronosPreview(),
          5 => const _LiguesPreview(),
          _ => const _HomePreview(),
        },
      ),
    );
  }
}

class _HomePreview extends StatelessWidget {
  const _HomePreview();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      children: [
        const PronoV2SeasonCard(
          rankLabel: '172e',
          rankCaption: 'sur 1653',
          pointsLabel: '36',
          streakLabel: '2 matchs de série',
          xpLabel: 'Niv. 3 · 110 XP vers le suivant',
          xpProgress: 0.42,
        ),
        const SizedBox(height: 28),
        const PronoV2SectionTitle(title: 'Prochain match'),
        const SizedBox(height: 12),
        const PronoV2FixtureCard(
          flush: true,
          competition: 'Régional 1',
          dateLabel: 'Sam. 16 janv. · 17:30',
          team1: 'Sedan Ardennes CS',
          team2: 'Épernay Champagne RC',
          phaseLabel: 'À JOUER',
          cta: 'Faire mon prono',
        ),
        const SizedBox(height: 28),
        const PronoV2SectionTitle(title: 'Mon XI'),
        const SizedBox(height: 8),
        Text(
          'Sedan – Épernay · encore ouvert',
          style: PronoV2Type.meta,
        ),
        const SizedBox(height: 28),
        const PronoV2SectionTitle(title: 'Buteur'),
        const SizedBox(height: 8),
        Text(
          'Ton choix : T. Dutitre',
          style: PronoV2Type.meta,
        ),
      ],
    );
  }
}

class _MatchesPreview extends StatelessWidget {
  const _MatchesPreview();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 8, bottom: 120),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: PronoV2SectionTitle(title: 'À jouer'),
        ),
        PronoV2FixtureCard(
          competition: 'Régional 1',
          dateLabel: 'Sam. 16 janv. · 17:30',
          team1: 'Sedan Ardennes CS',
          team2: 'Épernay Champagne RC',
          phaseLabel: 'À JOUER',
          cta: 'Faire mon prono',
        ),
        PronoV2FixtureCard(
          competition: 'Coupe de France',
          dateLabel: 'Dim. 18 janv. · 14:00',
          team1: 'CS Sedan Ardennes',
          team2: 'Reims Sainte-Anne',
          phaseLabel: 'BIENTÔT',
          cta: 'Bientôt',
          ctaEnabled: false,
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: PronoV2SectionTitle(title: 'Joués'),
        ),
        PronoV2FixtureCard(
          competition: 'Régional 1',
          dateLabel: 'Sam. 9 janv.',
          team1: 'Sedan Ardennes CS',
          team2: 'Thaon ES',
          phaseLabel: 'TERMINÉ',
          scoreLabel: '2 – 0',
          pronoLine: 'Ton prono 2–0 · +3',
          cta: 'Mon prono',
        ),
      ],
    );
  }
}

class _ProgressPreview extends StatelessWidget {
  const _ProgressPreview();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
      children: [
        const PronoV2StreakCard(streak: 2),
        const SizedBox(height: 12),
        const PronoV2CompoCard(
          lineupPoints: 4,
          perfectXi: 1,
          xpNote: 'Et de l’XP : +3 si 9/11, +6 si 10/11, +10 si 11/11.',
        ),
        const SizedBox(height: 28),
        const PronoV2SectionTitle(title: 'Classement', action: 'Tout voir'),
        const SizedBox(height: 10),
        const PronoV2Standings(
          rows: [
            PronoV2Standing(rank: 1, name: 'Julien L.', points: '114'),
            PronoV2Standing(rank: 2, name: 'Benoît P.', points: '110'),
            PronoV2Standing(rank: 3, name: 'Lio B.', points: '107'),
            PronoV2Standing(rank: 4, name: 'Tony R.', points: '105'),
            PronoV2Standing(rank: 172, name: 'Toi', points: '36', me: true),
          ],
        ),
      ],
    );
  }
}

class _CompoPreview extends StatelessWidget {
  const _CompoPreview();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: homeBg,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 40),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('XI PROBABLE · SEDAN', style: PronoV2Type.eyebrow),
                const SizedBox(height: 6),
                Text(
                  'Compose ton XI Sedan probable',
                  style: PronoV2Type.title.copyWith(fontSize: 30),
                ),
                const SizedBox(height: 8),
                Text(
                  'Choisis les 11 titulaires de Sedan.',
                  style: PronoV2Type.meta,
                ),
                const SizedBox(height: 4),
                Text(
                  'Plus que 31 j 4 h avant que la composition se verrouille.',
                  style: PronoV2Type.meta,
                ),
                SizedBox(height: 16),
                PronoV2XiBareme(
                  xpNote:
                      'Points de classement. Ton XI rapporte aussi de l’XP.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const PronoV2XiBoard(
            team1: 'Sedan Ardennes CS',
            team2: 'Épernay Champagne RC',
            value: '—',
            note: 'ENCORE 11 JOUEURS',
            counts: {'GB': 0, 'DEF': 0, 'MIL': 0, 'ATT': 0},
            progress: 0,
          ),
          SizedBox(height: 18),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: PronoV2SectionTitle(title: 'Gardiens  3'),
          ),
          PronoV2XiPlayerRow(
            number: '1',
            name: 'Yannis Maronne',
            position: 'GB',
            selected: false,
          ),
          PronoV2XiPlayerRow(
            number: '16',
            name: 'Anthony Mfa',
            position: 'GB',
            selected: false,
          ),
          PronoV2XiPlayerRow(
            number: '30',
            name: 'N\'Taly Camara',
            position: 'GB',
            selected: true,
          ),
        ],
      ),
    );
  }
}

class _MesPronosPreview extends StatelessWidget {
  const _MesPronosPreview();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Text(
          'Tes journées, du plus récent au plus ancien.',
          style: PronoV2Type.meta,
        ),
        const SizedBox(height: 16),
        Text('SAM. 9 JANV.', style: PronoV2Type.kicker),
        const SizedBox(height: 8),
        const PronoV2FixtureCard(
          flush: true,
          competition: 'Régional 1',
          dateLabel: 'Terminé',
          team1: 'Sedan Ardennes CS',
          team2: 'Thaon ES',
          phaseLabel: 'TERMINÉ',
          scoreLabel: '2 – 0',
          pronoLine: 'Ton prono 2–0 · +3',
          cta: 'Mon prono',
        ),
        const SizedBox(height: 18),
        Text('SAM. 16 JANV.', style: PronoV2Type.kicker),
        const SizedBox(height: 8),
        const PronoV2FixtureCard(
          flush: true,
          competition: 'Régional 1',
          dateLabel: 'À jouer',
          team1: 'Sedan Ardennes CS',
          team2: 'Épernay Champagne RC',
          phaseLabel: 'À JOUER',
          pronoLine: 'Ton prono 1–1',
          cta: 'Mon prono',
        ),
      ],
    );
  }
}

class _LiguesPreview extends StatelessWidget {
  const _LiguesPreview();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        const PronoV2InkBanner(
          kicker: 'Vestiaire',
          title: 'Entre potes',
          subtitle: 'Ligues, duels, amis. Le classement est en dessous.',
        ),
        const SizedBox(height: 18),
        const PronoV2SectionTitle(title: 'Entre potes'),
        const PronoV2LinkRow(
          icon: Icons.shield_outlined,
          title: 'Ligues privées',
          subtitle: 'Crée ou rejoins une ligue entre potes.',
        ),
        const PronoV2LinkRow(
          icon: Icons.sports_martial_arts_rounded,
          title: 'Duels',
          subtitle: 'Tes défis. Pour en lancer un : Amis.',
        ),
        const PronoV2LinkRow(
          icon: Icons.people_rounded,
          title: 'Amis',
          subtitle: 'Pour inviter en ligue ou en duel.',
        ),
        const SizedBox(height: 16),
        const PronoV2SectionTitle(title: 'Classements'),
        const PronoV2LinkRow(
          icon: Icons.leaderboard_rounded,
          title: 'Le peloton',
          subtitle: 'Le classement de la saison.',
        ),
        const PronoV2LinkRow(
          icon: Icons.flag_outlined,
          title: 'Top ligues',
          subtitle: 'Les vestiaires les plus forts.',
        ),
      ],
    );
  }
}

class _PronosticPreview extends StatelessWidget {
  const _PronosticPreview();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: homeBg,
      child: Column(
        children: [
          PronoPageHeader(
            title: 'Pronostic',
            kicker: 'Équipe première',
            subtitle: 'Score et compo, même feuille.',
            pageAccent: PronoPageAccent.accueil,
          ),
          PronoPredictStage(
            kicker: 'Mardi 16 décembre · 01h28',
            stamp: 'Ouvert',
            team1: 'Sedan Ardennes CS',
            team2: 'Épernay Champagne RC',
            score1: 0,
            score2: 0,
            hasPrediction: false,
            onScore1Changed: _setScore,
            onScore2Changed: _setScore,
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 18, 20, 0),
            child: PronoTendencyBars(
              team1: 'Sedan Ardennes CS',
              team2: 'Épernay Champagne RC',
              homePct: 68,
              drawPct: 14,
              awayPct: 18,
              total: 42,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: PronoInkCta(label: 'Pronostiquer', onTap: _noop),
          ),
        ],
      ),
    );
  }
}

void _noop() {}

void _setScore(int value) {}

class _XiComparePreview extends StatelessWidget {
  const _XiComparePreview();

  @override
  Widget build(BuildContext context) {
    SedanSquadPlayer p(int n, String pos) => SedanSquadPlayer(
          id: '$n',
          name: 'N$n',
          number: n,
          position: pos,
        );
    final supporters = [
      p(1, 'GB'),
      p(4, 'DEF'),
      p(25, 'DEF'),
      p(11, 'DEF'),
      p(23, 'DEF'),
      p(28, 'MIL'),
      p(7, 'MIL'),
      p(14, 'MIL'),
      p(24, 'ATT'),
      p(10, 'ATT'),
      p(9, 'ATT'),
    ];
    final official = [
      p(1, 'GB'),
      p(11, 'DEF'),
      p(25, 'DEF'),
      p(4, 'DEF'),
      p(23, 'DEF'),
      p(14, 'MIL'),
      p(7, 'MIL'),
      p(28, 'MIL'),
      p(24, 'ATT'),
      p(9, 'ATT'),
      p(10, 'ATT'),
    ];
    return ColoredBox(
      color: homeBg,
      child: Column(
        children: [
          const PronoPageHeader(
            title: 'Pronostic',
            kicker: 'Équipe première',
            subtitle: 'Score et compo, même feuille.',
            pageAccent: PronoPageAccent.accueil,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Text(
                  '8/11 · +1 pt',
                  style: PronoV2Type.kicker.copyWith(color: homeGreen),
                ),
                const SizedBox(height: 12),
                XiMiniPitch(
                  players: xiFormationSlots(supporters),
                  faceSize: 44,
                  kicker: 'Vestiaire',
                  caption: 'Compo des supporters',
                  meta: '8/11',
                  showVerdict: true,
                  validatedPlayerIds: {
                    for (final player in supporters)
                      if (player.number != 11 && player.number != 14)
                        player.id,
                  },
                ),
                const SizedBox(height: 14),
                XiMiniPitch(
                  players: xiFormationSlots(official),
                  faceSize: 44,
                  kicker: 'Officiel',
                  caption: 'La bonne compo',
                  meta: 'Feuille du club',
                  reference: true,
                  showVerdict: true,
                  verdictAllCorrect: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiguesJoinCard extends StatelessWidget {
  const _LiguesJoinCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: homeSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: homeBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'REJOINDRE',
            style: PronoV2Type.kicker.copyWith(color: homeGreen),
          ),
          const SizedBox(height: 6),
          Text(
            'Un code de pote',
            style: GoogleFonts.barlowCondensed(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              height: 1,
              color: homeInk,
            ),
          ),
          const SizedBox(height: 12),
          const PronoInkCta(label: 'Rejoindre', onTap: _noop),
        ],
      ),
    );
  }
}

class _PelotonPreview extends StatelessWidget {
  const _PelotonPreview();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: homeBg,
      child: Column(
        children: [
          PronoPageHeader.social(
            title: 'Le peloton',
            kicker: 'Classement',
            subtitle: 'Points de championnat, hors duels.',
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: const [
                PronoV2Standings(
                  rows: [
                    PronoV2Standing(rank: 1, name: 'Julien L.', points: '114'),
                    PronoV2Standing(rank: 2, name: 'Benoît P.', points: '110'),
                    PronoV2Standing(rank: 3, name: 'Lio B.', points: '107'),
                    PronoV2Standing(rank: 4, name: 'Tony R.', points: '105'),
                    PronoV2Standing(rank: 172, name: 'Toi', points: '36', me: true),
                  ],
                ),
                SizedBox(height: 16),
                PronoV2MyRankCard(
                  rankLabel: '172e',
                  detail: 'sur 1653 · 36 pts',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubpagePreview extends StatelessWidget {
  final int kind;

  const _SubpagePreview({required this.kind});

  @override
  Widget build(BuildContext context) {
    final (title, kicker, subtitle, body) = switch (kind) {
      8 => (
          'Duels',
          'Vestiaire',
          'Scores fun, hors championnat.',
          const [
            PronoV2LinkRow(
              icon: Icons.sports_martial_arts_rounded,
              title: 'Lancer un duel',
              subtitle: 'Choisis un ami, puis un match.',
            ),
            PronoV2LinkRow(
              icon: Icons.hourglass_top_rounded,
              title: 'En attente',
              subtitle: 'Julien L. · Sedan – Épernay',
            ),
          ],
        ),
      9 => (
          'Amis',
          'Vestiaire',
          'Invitations et amis confirmés.',
          const [
            PronoV2LinkRow(
              icon: Icons.person_add_alt_1_rounded,
              title: 'Benoît P.',
              subtitle: 'Veut devenir ton ami',
            ),
            PronoV2LinkRow(
              icon: Icons.people_rounded,
              title: 'Julien L.',
              subtitle: 'Ami confirmé',
            ),
          ],
        ),
      10 => (
          'Top ligues',
          'Peloton',
          'Moyenne de points par membre.',
          const [
            PronoV2RankLine(rank: '1', name: 'Les Vert et Rouge', points: '42'),
            PronoV2RankLine(rank: '2', name: 'Kop Nord', points: '38'),
            PronoV2RankLine(rank: '3', name: 'Tribune Est', points: '31'),
          ],
        ),
      _ => (
          'Ligues privées',
          'Vestiaire',
          'Créer ou rejoindre un salon.',
          const [
            _LiguesJoinCard(),
            SizedBox(height: 16),
            PronoV2SectionTitle(title: 'Créer'),
            PronoV2LinkRow(
              icon: Icons.shield_outlined,
              title: 'Nouvelle ligue',
              subtitle: 'Un nom, un emblème, un code à partager.',
            ),
          ],
        ),
    };
    return ColoredBox(
      color: homeBg,
      child: Column(
        children: [
          PronoPageHeader.social(
            title: title,
            kicker: kicker,
            subtitle: subtitle,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: body,
            ),
          ),
        ],
      ),
    );
  }
}

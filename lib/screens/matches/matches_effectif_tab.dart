import 'package:flutter/material.dart';

import '../../models/sedan_squad.dart';
import '../../navigation/main_shell_insets.dart';
import '../../services/sedan_squad_service.dart';
import '../../widgets/xi_mini_pitch.dart';
import '../calendar/theme/calendar_theme.dart';
import '../calendar/theme/calendar_type.dart';
import '../calendar/widgets/calendar_ui.dart';
import '../in_app_web_screen.dart';

/// Onglet calendrier « Effectif » — portraits R1 / R2 + lien club.
class MatchesEffectifTab extends StatelessWidget {
  const MatchesEffectifTab({
    super.key,
    this.team = SedanSquadTeam.r1,
  });

  final SedanSquadTeam team;

  @override
  Widget build(BuildContext context) {
    final bottom = MainShellInsets.tabScrollTail(context, extra: 8);
    final accent =
        team == SedanSquadTeam.r2 ? CalendarTheme.goldDeep : CalendarTheme.green;

    return StreamBuilder<SedanSquad>(
      stream: SedanSquadService.watch(team),
      builder: (context, snap) {
        if (snap.hasError) {
          return ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.only(bottom: bottom),
            children: const [
              CalendarErrorState(
                title: 'Effectif indisponible',
                body:
                    'Impossible de charger l’effectif Sedan. '
                    'Vérifie ta connexion et réessaie.',
              ),
            ],
          );
        }

        if (!snap.hasData) {
          return ListView(
            padding: EdgeInsets.only(top: 8, bottom: bottom),
            children: const [CalendarLoadingTape(rows: 6)],
          );
        }

        final squad = snap.data!;
        if (squad.isEmpty) {
          return ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.only(bottom: bottom),
            children: [
              CalendarEmptyState(
                icon: Icons.groups_outlined,
                title: 'Effectif ${team.label} à venir',
                body:
                    'Les joueurs CSSA ${team.label} n’ont pas encore été '
                    'synchronisés. Le lien club reste disponible.',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  CalendarTheme.gutter,
                  0,
                  CalendarTheme.gutter,
                  0,
                ),
                child: _ClubLinkButton(team: team, accent: accent),
              ),
            ],
          );
        }

        final groups = squad.groupedByPosition();
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            CalendarTheme.gutter,
            12,
            CalendarTheme.gutter,
            bottom,
          ),
          children: [
            Text(
              'EFFECTIF ${team.label}',
              style: CalendarType.kicker.copyWith(
                color: CalendarTheme.ink,
                fontSize: 13,
                letterSpacing: 1.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              team == SedanSquadTeam.r2
                  ? 'Réserve · CS Sedan Ardennes'
                  : 'Séniors · CS Sedan Ardennes',
              style: CalendarType.meta,
            ),
            const SizedBox(height: 12),
            _ClubLinkButton(team: team, accent: accent),
            const SizedBox(height: 18),
            for (final group in groups) ...[
              Text(
                group.$1.toUpperCase(),
                style: CalendarType.kicker.copyWith(
                  color: accent,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 8),
              for (final player in group.$2) ...[
                _EffectifPlayerRow(player: player, accent: accent),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _ClubLinkButton extends StatelessWidget {
  const _ClubLinkButton({required this.team, required this.accent});

  final SedanSquadTeam team;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CalendarTheme.surface,
      child: InkWell(
        onTap: () {
          final uri = Uri.parse(team.effectifsAnchorUrl);
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => InAppWebScreen(
                title: 'Effectif ${team.label}',
                uri: uri,
              ),
            ),
          );
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: accent, width: 3),
              top: const BorderSide(color: CalendarTheme.hairline),
              right: const BorderSide(color: CalendarTheme.hairline),
              bottom: const BorderSide(color: CalendarTheme.hairline),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.public_rounded, size: 18, color: accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Voir sur cs-sedan.fr',
                  style: CalendarType.label.copyWith(color: CalendarTheme.ink),
                ),
              ),
              Text(
                '#${team.name}',
                style: CalendarType.kicker.copyWith(color: accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EffectifPlayerRow extends StatelessWidget {
  const _EffectifPlayerRow({
    required this.player,
    required this.accent,
  });

  final SedanSquadPlayer player;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: const BoxDecoration(
        color: CalendarTheme.surface,
        border: Border(
          bottom: BorderSide(color: CalendarTheme.hairline),
        ),
      ),
      child: Row(
        children: [
          SedanPlayerFace(
            player: player,
            size: 40,
            occupied: true,
            frame: player.isCoach
                ? SedanPlayerFrameStyle.prestige
                : SedanPlayerFrameStyle.club,
            border: player.isCoach
                ? null
                : accent.withValues(alpha: 0.55),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CalendarType.title.copyWith(fontSize: 16),
                ),
                if (player.isCoach)
                  Text(
                    player.position ?? 'Entraîneur',
                    style: CalendarType.meta,
                  )
                else if (player.number != null)
                  Text(
                    'N°${player.number}',
                    style: CalendarType.meta,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

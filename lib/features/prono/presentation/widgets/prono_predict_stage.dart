import 'package:flutter/material.dart';

import '../../../../screens/matches/matches_helpers.dart';
import '../../../../widgets/dvcr_match_card.dart';
import '../theme/prono_theme.dart';
import '../theme/prono_type.dart';

/// Feuille de prono — même papier que les cartes match de l’accueil.
///
/// Ivoire, écussons, chiffres encre, steppers verts. Pas de dalle sombre :
/// le sombre reste réservé aux héros média de l’accueil.
class PronoPredictStage extends StatelessWidget {
  final String kicker;
  final String? stamp;
  final String team1;
  final String team2;
  final String? logo1;
  final String? logo2;
  final int score1;
  final int score2;
  final ValueChanged<int>? onScore1Changed;
  final ValueChanged<int>? onScore2Changed;
  final bool locked;
  final bool hasPrediction;
  final int? actual1;
  final int? actual2;
  final bool actualIsLive;

  const PronoPredictStage({
    super.key,
    required this.kicker,
    this.stamp,
    required this.team1,
    required this.team2,
    this.logo1,
    this.logo2,
    required this.score1,
    required this.score2,
    this.onScore1Changed,
    this.onScore2Changed,
    this.locked = false,
    this.hasPrediction = true,
    this.actual1,
    this.actual2,
    this.actualIsLive = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: PronoArenaTheme.surface,
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(18),
          ),
          border: const Border(
            bottom: BorderSide(color: PronoArenaTheme.hairline),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x120A1C18),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(
              height: 3,
              child: ColoredBox(color: PronoArenaTheme.greenBright),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              kicker.toUpperCase(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: PronoType.kicker.copyWith(
                                color: PronoArenaTheme.green,
                                fontSize: 12,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: 28,
                              height: 3,
                              color: PronoArenaTheme.gold,
                            ),
                          ],
                        ),
                      ),
                      if (stamp != null && stamp!.isNotEmpty) ...[
                        const SizedBox(width: 10),
                        _StageStamp(label: stamp!),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),
                  _CrestRow(name: team1, url: logo1, name2: team2, url2: logo2),
                  const SizedBox(height: 8),
                  _NameRow(team1: team1, team2: team2),
                  if (locked && !hasPrediction) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Tu n’as pas posé de score sur ce match.',
                      textAlign: TextAlign.center,
                      style: PronoType.caption,
                    ),
                  ] else ...[
                    const SizedBox(height: 4),
                    _ScoreRow(score1: score1, score2: score2),
                    if (!locked &&
                        (onScore1Changed != null || onScore2Changed != null)) ...[
                      const SizedBox(height: 12),
                      _StepRow(
                        score1: score1,
                        score2: score2,
                        on1: onScore1Changed,
                        on2: onScore2Changed,
                      ),
                    ],
                  ],
                  if (locked && hasPrediction) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Ton prono  $score1–$score2',
                      textAlign: TextAlign.center,
                      style: PronoType.kicker.copyWith(
                        color: PronoArenaTheme.green,
                        letterSpacing: 0.4,
                      ),
                    ),
                    if (actual1 != null && actual2 != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${actualIsLive ? 'Score actuel' : 'Résultat'}  $actual1–$actual2',
                        textAlign: TextAlign.center,
                        style: PronoType.meta.copyWith(
                          color: PronoArenaTheme.text,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tampon or — « prono posé », lisible sans être un badge de gamification.
class _StageStamp extends StatelessWidget {
  final String label;

  const _StageStamp({required this.label});

  @override
  Widget build(BuildContext context) {
    final key = label.toLowerCase();
    final open = key == 'ouvert';
    final live = key.contains('cours');
    final fg = open
        ? Colors.white
        : live
            ? PronoArenaTheme.red
            : PronoArenaTheme.green;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: open ? PronoArenaTheme.green : const Color(0xFFF3F5F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: open
              ? PronoArenaTheme.green
              : live
                  ? PronoArenaTheme.red
                  : PronoArenaTheme.greenBright,
        ),
      ),
      child: Text(
        label.toUpperCase(),
        style: PronoType.kicker.copyWith(
          letterSpacing: 1.1,
          color: fg,
        ),
      ),
    );
  }
}

class _CrestRow extends StatelessWidget {
  final String name;
  final String? url;
  final String name2;
  final String? url2;

  const _CrestRow({
    required this.name,
    required this.url,
    required this.name2,
    required this.url2,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Center(child: PronoStageCrest(url: url, name: name, size: 58)),
        ),
        const SizedBox(width: 28),
        Expanded(
          child: Center(
            child: PronoStageCrest(url: url2, name: name2, size: 58),
          ),
        ),
      ],
    );
  }
}

class _NameRow extends StatelessWidget {
  final String team1;
  final String team2;

  const _NameRow({required this.team1, required this.team2});

  @override
  Widget build(BuildContext context) {
    Widget label(String name) {
      final sedan = isSedanTeam(name);
      return Text(
        name.toUpperCase(),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: PronoType.fixture.copyWith(
          color: sedan ? PronoArenaTheme.green : PronoArenaTheme.text,
          fontSize: 14,
          height: 1.1,
          fontWeight: FontWeight.w800,
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: label(team1)),
        const SizedBox(width: 28),
        Expanded(child: label(team2)),
      ],
    );
  }
}

class _ScoreRow extends StatelessWidget {
  final int score1;
  final int score2;

  const _ScoreRow({required this.score1, required this.score2});

  @override
  Widget build(BuildContext context) {
    Widget n(int v) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$v',
            textAlign: TextAlign.center,
            style: PronoType.numeralStage.copyWith(
              color: PronoArenaTheme.text,
              fontSize: 64,
            ),
          ),
        );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: n(score1)),
        Text(
          '–',
          style: PronoType.numeralStage.copyWith(
            color: PronoArenaTheme.goldDeep,
            fontSize: 28,
          ),
        ),
        Expanded(child: n(score2)),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  final int score1;
  final int score2;
  final ValueChanged<int>? on1;
  final ValueChanged<int>? on2;

  const _StepRow({
    required this.score1,
    required this.score2,
    required this.on1,
    required this.on2,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Center(
            child: on1 == null
                ? const SizedBox(height: 40)
                : _StageStepper(value: score1, onChanged: on1!),
          ),
        ),
        const SizedBox(width: 28),
        Expanded(
          child: Center(
            child: on2 == null
                ? const SizedBox(height: 40)
                : _StageStepper(value: score2, onChanged: on2!),
          ),
        ),
      ],
    );
  }
}

/// − / + en pastille club, pas un segment de calculatrice.
class _StageStepper extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;

  const _StageStepper({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        decoration: BoxDecoration(
          color: PronoArenaTheme.scaffoldTop,
          border: Border.all(color: PronoArenaTheme.border),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StageStepBtn(
              icon: Icons.remove_rounded,
              enabled: value > 0,
              onTap: value > 0 ? () => onChanged(value - 1) : null,
            ),
            Container(width: 1, height: 40, color: PronoArenaTheme.hairline),
            _StageStepBtn(
              icon: Icons.add_rounded,
              enabled: true,
              onTap: () => onChanged(value + 1),
            ),
          ],
        ),
      ),
    );
  }
}

class _StageStepBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  const _StageStepBtn({
    required this.icon,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: PronoArenaTheme.green.withValues(alpha: 0.08),
        child: SizedBox(
          width: 48,
          height: 40,
          child: Icon(
            icon,
            size: 20,
            color: enabled ? PronoArenaTheme.green : PronoArenaTheme.textSoft,
          ),
        ),
      ),
    );
  }
}

/// Écusson sur encre — disque blanc, le logo respire.
class PronoStageCrest extends StatelessWidget {
  final String? url;
  final String name;
  final double size;

  const PronoStageCrest({
    super.key,
    required this.url,
    required this.name,
    this.size = 56,
  });

  @override
  Widget build(BuildContext context) {
    return DvcrClubCrest(url: url, teamName: name, size: size);
  }
}

/// Club sous l’écusson — même langage que Mes pronos / feuille de score.
class PronoClubSide extends StatelessWidget {
  final String name;
  final String? logoUrl;
  final double crestSize;
  final bool onInk;

  const PronoClubSide({
    super.key,
    required this.name,
    required this.logoUrl,
    this.crestSize = 40,
    this.onInk = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          PronoStageCrest(url: logoUrl, name: name, size: crestSize),
          const SizedBox(height: 8),
          Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PronoType.fixture.copyWith(
              fontSize: 15,
              height: 1.1,
              color: onInk ? Colors.white : PronoArenaTheme.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// Bandeau pleine largeur : écusson — TON XI / n/11 + pts — écusson.
class PronoXiScoreboard extends StatelessWidget {
  final String team1;
  final String? logo1;
  final String team2;
  final String? logo2;
  final String kicker;
  final String value;
  final bool onInk;

  const PronoXiScoreboard({
    super.key,
    required this.team1,
    this.logo1,
    required this.team2,
    this.logo2,
    required this.kicker,
    required this.value,
    this.onInk = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: PronoClubSide(
              name: team1,
              logoUrl: logo1,
              onInk: onInk,
            ),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      kicker,
                      style: onInk
                          ? PronoType.kickerGold
                          : PronoType.kickerGoldPaper,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: PronoType.scoreCompact.copyWith(
                        fontSize: 26,
                        color: onInk ? Colors.white : PronoArenaTheme.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: PronoClubSide(
              name: team2,
              logoUrl: logo2,
              onInk: onInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// Trois barres 1 / N / 2 — la tendance sous la feuille de score.
class PronoTendencyBars extends StatelessWidget {
  final String team1;
  final String team2;
  final int homePct;
  final int drawPct;
  final int awayPct;
  final int total;

  const PronoTendencyBars({
    super.key,
    required this.team1,
    required this.team2,
    required this.homePct,
    required this.drawPct,
    required this.awayPct,
    required this.total,
  });

  String _short(String name) {
    final t = name.trim();
    if (t.isEmpty) return '—';
    if (t.length <= 14) return t;
    return '${t.substring(0, 13)}…';
  }

  @override
  Widget build(BuildContext context) {
    final empty = total <= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 16, height: 3, color: PronoArenaTheme.gold),
            const SizedBox(width: 10),
            Text(
              'TENDANCE DU VESTIAIRE',
              style: PronoType.kicker.copyWith(color: PronoArenaTheme.text),
            ),
            const Spacer(),
            if (!empty)
              Text(
                total > 1 ? '$total pronos' : '$total prono',
                style: PronoType.meta,
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (empty)
          Text(
            'Personne n’a encore parlé. Sois le premier à poser ton score.',
            style: PronoType.caption,
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Bar(
                pct: homePct,
                label: _short(team1),
                color: PronoArenaTheme.green,
                align: CrossAxisAlignment.start,
              ),
              const SizedBox(width: 10),
              _Bar(
                pct: drawPct,
                label: 'Nul',
                color: const Color(0xFFC4BDAE),
                align: CrossAxisAlignment.center,
              ),
              const SizedBox(width: 10),
              _Bar(
                pct: awayPct,
                label: _short(team2),
                color: PronoArenaTheme.red,
                align: CrossAxisAlignment.end,
              ),
            ],
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  final int pct;
  final String label;
  final Color color;
  final CrossAxisAlignment align;

  const _Bar({
    required this.pct,
    required this.label,
    required this.color,
    required this.align,
  });

  @override
  Widget build(BuildContext context) {
    final h = pct <= 0 ? 6.0 : (8 + 44 * pct / 100);
    final textAlign = switch (align) {
      CrossAxisAlignment.end => TextAlign.right,
      CrossAxisAlignment.center => TextAlign.center,
      _ => TextAlign.left,
    };
    return Expanded(
      child: Column(
        crossAxisAlignment: align,
        children: [
          Text(
            '$pct%',
            textAlign: textAlign,
            style: PronoType.scoreCompact.copyWith(fontSize: 18, color: color),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: switch (align) {
              CrossAxisAlignment.end => Alignment.centerRight,
              CrossAxisAlignment.center => Alignment.center,
              _ => Alignment.centerLeft,
            },
            child: FractionallySizedBox(
              widthFactor: 1,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  height: h,
                  decoration: BoxDecoration(
                    color: pct <= 0 ? PronoArenaTheme.surfaceMuted : color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign,
            style: PronoType.meta,
          ),
        ],
      ),
    );
  }
}

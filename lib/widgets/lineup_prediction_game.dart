import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../features/prono/domain/prono_lock.dart';
import '../features/prono/presentation/shell/prono_v2_chrome.dart';
import '../features/prono/presentation/theme/prono_theme.dart';
import '../features/prono/presentation/theme/prono_type.dart';
import '../features/prono/presentation/widgets/prono_ui.dart';
import '../models/crowd_xi.dart';
import '../models/lineup_prediction.dart';
import '../models/lineup_xi_verdict.dart';
import '../models/match_lineup.dart';
import '../models/match_model.dart';
import '../models/sedan_squad.dart';
import 'xi_player_verdict_list.dart';
import '../services/lineup_prediction_service.dart';
import '../services/sedan_squad_service.dart';
import 'dvcr_toast.dart';
import 'lineup_lock_countdown.dart';
import 'xi_mini_pitch.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  Jeu « XI probable Sedan » — langage Journal du Sanglier.
//
//  RÉGLURE  → l'effectif : gouttière de numéros, filets, zéro carte empilée.
//  ENCRE    → une seule dalle, le tableau d'affichage de la sélection. Le jeu
//             vit dans un onglet de la fiche match : c'est la seule matière
//             sombre pleine largeur qu'on s'autorise ici.
// ═══════════════════════════════════════════════════════════════════════════

const PronoPageAccent _accent = PronoPageAccent.accueil;
const EdgeInsets _hPad =
    EdgeInsets.symmetric(horizontal: PronoArenaTheme.gutter);

/// Jeu fan : composer un XI Sedan probable avant publication officielle.
class LineupPredictionGame extends StatefulWidget {
  final MatchModel match;
  final MatchLineups lineups;
  final Map<String, dynamic> matchDoc;

  /// Dans la feuille de prono (scroll parent) : pas de ListView interne.
  final bool embedded;

  const LineupPredictionGame({
    super.key,
    required this.match,
    required this.lineups,
    required this.matchDoc,
    this.embedded = false,
  });

  @override
  State<LineupPredictionGame> createState() => _LineupPredictionGameState();
}

class _LineupPredictionGameState extends State<LineupPredictionGame> {
  final Set<String> _selectedIds = {};
  bool _saving = false;
  bool _hydrated = false;

  bool get _locked => LineupPredictionService.isPredictionLockedFromMatchDoc(
        widget.matchDoc,
        match: widget.match,
        lineups: widget.lineups,
      );

  bool get _tooEarly =>
      LineupPredictionService.isPredictionTooEarly(widget.match);

  bool get _canEdit => LineupPredictionService.canEditPrediction(
        match: widget.match,
        lineups: widget.lineups,
      );

  void _notify(String message, {DvcrToastVariant variant = DvcrToastVariant.info}) {
    showDvcrToast(context, message, variant: variant);
  }

  Future<void> _save(List<SedanSquadPlayer> squadPlayers) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _notify('Connecte-toi pour enregistrer ton XI.');
      return;
    }
    if (_selectedIds.length != LineupPrediction.requiredPlayers) {
      _notify(
        'Choisis exactement ${LineupPrediction.requiredPlayers} joueurs '
        '(${_selectedIds.length} sélectionné${_selectedIds.length > 1 ? 's' : ''}).',
      );
      return;
    }
    if (!_canEdit) {
      _notify(
        LineupPredictionService.userFacingWriteError(
          StateError(
            _tooEarly
                ? 'La composition n’est pas encore ouverte. '
                    'Reviens 7 jours avant le match.'
                : 'La composition est verrouillée. '
                    'Tu ne peux plus enregistrer ni modifier ton XI.',
          ),
          match: widget.match,
          lineups: widget.lineups,
          matchDoc: widget.matchDoc,
        ),
      );
      return;
    }
    final ordered = squadPlayers
        .where((p) => _selectedIds.contains(p.id))
        .toList();
    setState(() => _saving = true);
    try {
      await LineupPredictionService.savePrediction(
        LineupPrediction(
          id: LineupPrediction.docId(widget.match.id, user.uid),
          matchId: widget.match.id,
          uid: user.uid,
          displayName: user.displayName?.trim().isNotEmpty == true
              ? user.displayName!.trim()
              : 'Membre',
          playerNames: ordered.map((p) => p.name).toList(),
          playerIds: ordered.map((p) => p.id).toList(),
        ),
      );
      if (!mounted) return;
      _notify('XI probable enregistré !', variant: DvcrToastVariant.success);
    } catch (e) {
      if (!mounted) return;
      _notify(
        LineupPredictionService.userFacingWriteError(
          e,
          match: widget.match,
          lineups: widget.lineups,
          matchDoc: widget.matchDoc,
        ),
        variant: DvcrToastVariant.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!LineupPredictionService.isSedanMatch(widget.match)) {
      return const _EmptyLineupMessage();
    }

    final user = FirebaseAuth.instance.currentUser;
    final official =
        LineupPredictionService.hasOfficialSedanLineup(
      widget.lineups,
      widget.match,
    );

    if (official) {
      return _OfficialXiVerdictView(
        match: widget.match,
        lineups: widget.lineups,
        matchDoc: widget.matchDoc,
        embedded: widget.embedded,
      );
    }

    return StreamBuilder<SedanSquad>(
      stream: SedanSquadService.watch(),
      builder: (context, squadSnap) {
        if (squadSnap.hasError) {
          return const PronoEmptyState(
            icon: Icons.cloud_off_outlined,
            title: 'Effectif indisponible',
            body: 'Impossible de charger l’effectif Sedan pour le moment. '
                'Réessaie plus tard.',
            pageAccent: _accent,
          );
        }
        final squad = squadSnap.data ?? SedanSquad.empty;
        return StreamBuilder<LineupPrediction?>(
          stream: user == null
              ? Stream<LineupPrediction?>.value(null)
              : LineupPredictionService.watchUserPrediction(
                  widget.match.id,
                  user.uid,
                ),
          builder: (context, predSnap) {
            // Lecture refusée / stream cassé : on continue sans prono existant.
            final pred = predSnap.hasError ? null : predSnap.data;
            if (!_hydrated && pred != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted || _hydrated) return;
                setState(() {
                  _selectedIds.clear();
                  if (pred.playerIds.isNotEmpty) {
                    _selectedIds.addAll(pred.playerIds);
                  } else {
                    for (final p in squad.players) {
                      if (pred.playerNames.any(
                        (n) =>
                            n.trim().toLowerCase() == p.name.toLowerCase(),
                      )) {
                        _selectedIds.add(p.id);
                      }
                    }
                  }
                  _hydrated = true;
                });
              });
            }

            final locked =
                !_canEdit || _locked || (pred?.awarded == true);
            final full =
                _selectedIds.length >= LineupPrediction.requiredPlayers;

            return ListView(
              padding: const EdgeInsets.only(top: 16, bottom: 32),
              shrinkWrap: widget.embedded,
              physics: widget.embedded
                  ? const NeverScrollableScrollPhysics()
                  : null,
              children: [
                if (!widget.embedded)
                  Padding(
                    padding: _hPad,
                    child: _XiMasthead(
                      kickoff: widget.match.date,
                      locked: locked,
                      tooEarly: _tooEarly,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: locked
                        ? PronoV2LockedNote(
                            eyebrow: 'XI probable',
                            title: _tooEarly
                                ? compoOpensInLabel(widget.match.date)
                                : (pred == null
                                    ? 'XI verrouillé'
                                    : 'Ton XI est posé'),
                            body: _tooEarly
                                ? 'La compo ouvre 7 jours avant le match '
                                    'et se ferme 1 jour avant le coup d’envoi.'
                                : (pred == null
                                    ? 'Reviens la prochaine fois poser ton XI probable Sedan avant le verrouillage, pour gagner des points au classement.'
                                    : 'Verrouillé 24 h avant le coup d’envoi. 9/11 +1, 10/11 +2, 11/11 +3.'),
                          )
                        : Text(
                            'Choisis les 11 titulaires de Sedan.',
                            style: PronoV2Type.meta,
                          ),
                  ),
                if (user == null)
                  const PronoEmptyState(
                    icon: Icons.person_outline_rounded,
                    title: 'Connecte-toi pour jouer',
                    body: 'Ton XI probable est rattaché à ton compte DVCR.',
                    pageAccent: _accent,
                  )
                else if (squad.isEmpty)
                  const PronoEmptyState(
                    icon: Icons.groups_outlined,
                    title: 'Effectif à venir',
                    body: 'L’effectif Sedan n’est pas encore configuré — '
                        'reviens bientôt.',
                    pageAccent: _accent,
                  )
                else if (!(widget.embedded && locked && pred == null)) ...[
                  const SizedBox(height: 22),
                  _XiSelectionCounter(
                    match: widget.match,
                    selectedIds: _selectedIds,
                    squad: squad,
                    prediction: pred,
                    locked: locked,
                  ),
                  if (_selectedIds.length >=
                      LineupPrediction.requiredPlayers) ...[
                    const SizedBox(height: 16),
                    Padding(
                      padding: _hPad,
                      child: XiMiniPitch(
                        players: xiFormationSlots(
                          squad.players
                              .where((p) => _selectedIds.contains(p.id))
                              .toList(),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  for (final group in squad.groupedByPosition()) ...[
                    Padding(
                      padding: _hPad,
                      child: PronoSectionHeader(
                        title: group.$1,
                        countLabel: '${group.$2.length}',
                        pageAccent: _accent,
                      ),
                    ),
                    for (final p in group.$2)
                      _XiPlayerLine(
                        player: p,
                        selected: _selectedIds.contains(p.id),
                        squadFull: full,
                        locked: locked,
                        onTap: locked
                            ? null
                            : () {
                                final selected = _selectedIds.contains(p.id);
                                setState(() {
                                  if (selected) {
                                    _selectedIds.remove(p.id);
                                  } else if (_selectedIds.length <
                                      LineupPrediction.requiredPlayers) {
                                    _selectedIds.add(p.id);
                                  }
                                });
                              },
                      ),
                    const SizedBox(height: 18),
                  ],
                  if (!locked)
                    Padding(
                      padding: _hPad,
                      child: PronoInkCta(
                        label: pred == null
                            ? 'Enregistrer mon XI'
                            : 'Mettre à jour mon XI',
                        icon: Icons.edit_note_rounded,
                        busy: _saving,
                        onTap: _saving ? null : () => _save(squad.players),
                      ),
                    ),
                  Padding(
                    padding: _hPad,
                    child: PronoFootnote(
                      text:
                          'Les points s’ajoutent au classement Pronos, '
                          'l’XP à ta progression de palier.',
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

// ── En-tête éditorial ───────────────────────────────────────────────────────

/// Kicker fileté, titre condensé, barème en chiffres alignés.
class _XiMasthead extends StatelessWidget {
  final DateTime kickoff;
  final bool locked;
  final bool tooEarly;

  const _XiMasthead({
    required this.kickoff,
    required this.locked,
    this.tooEarly = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('XI PROBABLE · SEDAN', style: PronoV2Type.eyebrow),
        const SizedBox(height: 8),
        Text(
          tooEarly
              ? compoOpensInLabel(kickoff)
              : 'Compose ton XI Sedan probable',
          style: PronoV2Type.title.copyWith(fontSize: 30),
        ),
        const SizedBox(height: 8),
        Text(
          tooEarly
              ? 'Ouverture 7 jours avant le match · fermeture 1 jour avant.'
              : 'Choisis les 11 titulaires de Sedan.',
          style: PronoV2Type.meta,
        ),
        const SizedBox(height: 6),
        if (!tooEarly)
          LineupLockCountdown(
            kickoff: kickoff,
            locked: locked,
            style: PronoType.caption,
          ),
        const SizedBox(height: 16),
        const _XiXpNote(),
      ],
    );
  }
}

/// L'XP du XI vient en plus des points de classement — dit en une ligne pour
/// ne pas surcharger la réglure du barème.
class _XiXpNote extends StatelessWidget {
  const _XiXpNote();

  @override
  Widget build(BuildContext context) {
    return PronoXpScaleBuilder(
      builder: (context, xp) => PronoV2XiBareme(
        xpNote:
            'Points de classement. Ton XI rapporte aussi de l’XP : '
            '+${xp.xiNine}, +${xp.xiTen} ou +${xp.xiPerfect} XP — et '
            '+${xp.xiPlayed} XP rien que pour avoir joué.',
      ),
    );
  }
}

// ── Tableau d'affichage (la dalle d'encre de l'écran) ───────────────────────

/// Compteur de sélection — le moment fort du jeu, donc la seule matière
/// sombre pleine largeur de l'onglet.
///
/// Deux états sur le même tableau : la sélection en cours (n / 11, répartition
/// par poste, réglure de progression carrée) puis, une fois la compo publiée
/// et le prono scoré, le résultat et les points gagnés.
class _XiSelectionCounter extends StatelessWidget {
  final MatchModel match;
  final Set<String> selectedIds;
  final SedanSquad squad;
  final LineupPrediction? prediction;
  final bool locked;

  const _XiSelectionCounter({
    required this.match,
    required this.selectedIds,
    required this.squad,
    this.prediction,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context) {
    final n = selectedIds.length;
    const max = LineupPrediction.requiredPlayers;
    final complete = n >= max;
    final remaining = (max - n).clamp(0, max);
    final counts = <String, int>{
      for (final k in SedanSquadPositions.order) k: 0,
    };
    for (final p in squad.players) {
      if (!selectedIds.contains(p.id)) continue;
      final key = SedanSquadPositions.normalize(p.position);
      if (counts.containsKey(key)) {
        counts[key] = counts[key]! + 1;
      }
    }

    final pred = prediction;
    final scored = pred != null && pred.awarded;
    final matched = pred?.matchedCount;
    final points = pred?.points ?? 0;
    final shown = scored ? (matched ?? 0) : n;

    final progress = scored ? (matched ?? 0) / max : n / max;

    final String? note;
    if (scored) {
      note = matched == null
          ? 'RÉSULTAT ENREGISTRÉ'
          : '$matched BONS NOMS SUR $max';
    } else if (pred != null && locked) {
      note = 'TON XI EST ENREGISTRÉ · VERROUILLÉ';
    } else if (locked) {
      note = 'XI VERROUILLÉ · 24 H AVANT LE MATCH';
    } else if (!complete) {
      note = remaining == 1
          ? 'ENCORE 1 JOUEUR'
          : 'ENCORE $remaining JOUEURS';
    } else {
      note = 'XI COMPLET — tu peux encore modifier.';
    }

    return PronoV2XiBoard(
      team1: match.team1,
      team2: match.team2,
      logo1: match.logo1,
      logo2: match.logo2,
      value: scored
          ? '$shown/$max  +$points pt${points > 1 ? 's' : ''}'
          : shown == 0
              ? '—'
              : '$shown/$max',
      note: note,
      counts: counts,
      progress: progress,
    );
  }
}

class _XiPlayerLine extends StatelessWidget {
  final SedanSquadPlayer player;
  final bool selected;
  final bool squadFull;
  final bool locked;
  final VoidCallback? onTap;

  const _XiPlayerLine({
    required this.player,
    required this.selected,
    required this.squadFull,
    required this.locked,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dimmed = !selected && (squadFull || locked);
    final number = player.number?.toString() ?? '';

    return PronoV2XiPlayerRow(
      number: number,
      name: player.name,
      position: (player.position ?? '').toUpperCase(),
      selected: selected,
      dimmed: dimmed,
      onTap: onTap,
      leading: SedanPlayerFace(
        player: player,
        size: 32,
        occupied: true,
        selected: selected,
        foreground: dimmed ? PronoArenaTheme.textSoft : PronoArenaTheme.text,
      ),
    );
  }
}

// ── États ───────────────────────────────────────────────────────────────────

/// Trois terrains : ta compo, supporters, la bonne — or / rouge.
class _OfficialXiVerdictView extends StatelessWidget {
  final MatchModel match;
  final MatchLineups lineups;
  final Map<String, dynamic> matchDoc;
  final bool embedded;

  const _OfficialXiVerdictView({
    required this.match,
    required this.lineups,
    required this.matchDoc,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final starters = LineupPredictionService.sedanSide(lineups, match)
            ?.starters
            .where((e) => e.trim().isNotEmpty)
            .toList() ??
        const <String>[];
    return StreamBuilder<SedanSquad>(
      stream: SedanSquadService.watch(),
      builder: (context, squadSnap) {
        final squad = squadSnap.data ?? SedanSquad.empty;
        return StreamBuilder<LineupPrediction?>(
          stream: user == null
              ? Stream<LineupPrediction?>.value(null)
              : LineupPredictionService.watchUserPrediction(match.id, user.uid),
          builder: (context, predSnap) {
            final pred = predSnap.hasError ? null : predSnap.data;
            final verdict = LineupXiVerdict.resolve(
              prediction: pred,
              officialSedanStarters: starters,
              squad: squad,
            );
            final marks = LineupXiVerdict.marksFor(
              prediction: pred,
              officialSedanStarters: starters,
              squad: squad,
            );
            final crowd = CrowdXi.fromMatchDoc(matchDoc);
            return ListView(
              padding: const EdgeInsets.only(top: 16, bottom: 32),
              shrinkWrap: embedded,
              physics: embedded
                  ? const NeverScrollableScrollPhysics()
                  : null,
              children: [
                Padding(
                  padding: _hPad,
                  child: Text(
                    verdict.hasPrediction
                        ? '${verdict.matched}/11 · +${verdict.rankingPoints} pt${verdict.rankingPoints > 1 ? 's' : ''}'
                        : 'Tu n’as pas posé de XI.',
                    style: PronoType.kicker.copyWith(
                      color: PronoArenaTheme.green,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: _hPad,
                  child: XiComparePitches(
                    userMarks: marks,
                    crowd: crowd,
                    officialSedanStarters: starters,
                    squad: squad,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _EmptyLineupMessage extends StatelessWidget {
  const _EmptyLineupMessage();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: PronoEmptyState(
        icon: Icons.groups_outlined,
        title: 'Composition non disponible',
        body: 'Elle sera affichée dès sa publication.',
        pageAccent: _accent,
      ),
    );
  }
}

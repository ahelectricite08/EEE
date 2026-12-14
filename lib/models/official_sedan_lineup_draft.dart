import '../utils/player_name_normalize.dart';
import 'sedan_squad.dart';

/// Phase opérateur : d’abord les 11 titulaires, puis le banc.
enum OfficialSedanLineupPhase { xi, bench }

/// Brouillon de la **compo officielle** Sedan (pas le jeu fan « XI probable »).
///
/// Plafond banc = 7 (slots historiques de l’éditeur admin). Sauvegarde en
/// GB → DEF → MIL → ATT via [SedanSquad.sortLineupLabels].
class OfficialSedanLineupDraft {
  static const int xiSize = 11;
  static const int benchMax = 7;

  /// Id local d’un joueur saisi pour ce match, absent de l’effectif.
  static const String manualPrefix = 'manual_';

  OfficialSedanLineupPhase phase;
  final List<String> starterIds;
  final List<String> benchIds;
  final Map<String, String> cachedLineupNames;
  final List<String> unmatchedStarters;
  final List<String> unmatchedBench;

  /// Poste optionnel des joueurs [manualPrefix], pour l’ordre GB → ATT.
  final Map<String, String> manualPositions;

  OfficialSedanLineupDraft({
    OfficialSedanLineupPhase? phase,
    List<String>? starterIds,
    List<String>? benchIds,
    Map<String, String>? cachedLineupNames,
    List<String>? unmatchedStarters,
    List<String>? unmatchedBench,
    Map<String, String>? manualPositions,
  })  : starterIds = [...?starterIds],
        benchIds = [...?benchIds],
        cachedLineupNames = {...?cachedLineupNames},
        unmatchedStarters = [...?unmatchedStarters],
        unmatchedBench = [...?unmatchedBench],
        manualPositions = {...?manualPositions},
        phase = phase ??
            ((starterIds != null && starterIds.length >= xiSize)
                ? OfficialSedanLineupPhase.bench
                : OfficialSedanLineupPhase.xi);

  static bool isManualId(String id) => id.startsWith(manualPrefix);

  bool get hasManualPlayers =>
      starterIds.any(isManualId) || benchIds.any(isManualId);

  bool get xiComplete => starterIds.length >= xiSize;
  bool get benchFull => benchIds.length >= benchMax;
  int get xiCount => starterIds.length;
  int get benchCount => benchIds.length;

  factory OfficialSedanLineupDraft.fromNames({
    required List<String> starters,
    required List<String> substitutes,
    required SedanSquad squad,
  }) {
    final draft = OfficialSedanLineupDraft();
    for (final raw in starters) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      final player = squad.matchLineupLabel(name);
      if (player == null) {
        if (draft._nameTaken(name, squad)) continue;
        if (draft.starterIds.length >= xiSize) {
          draft.unmatchedStarters.add(name);
          continue;
        }
        draft._insertManual(label: name, toXi: true);
        continue;
      }
      if (draft.starterIds.contains(player.id)) continue;
      if (draft.starterIds.length >= xiSize) {
        draft.unmatchedStarters.add(name);
        continue;
      }
      draft.starterIds.add(player.id);
      draft.cachedLineupNames[player.id] = player.lineupName;
    }
    for (final raw in substitutes) {
      final name = raw.trim();
      if (name.isEmpty) continue;
      final player = squad.matchLineupLabel(name);
      if (player == null) {
        if (draft._nameTaken(name, squad)) continue;
        if (draft.benchIds.length >= benchMax) {
          draft.unmatchedBench.add(name);
          continue;
        }
        draft._insertManual(label: name, toXi: false);
        continue;
      }
      if (draft.starterIds.contains(player.id) ||
          draft.benchIds.contains(player.id)) {
        continue;
      }
      if (draft.benchIds.length >= benchMax) {
        draft.unmatchedBench.add(name);
        continue;
      }
      draft.benchIds.add(player.id);
      draft.cachedLineupNames[player.id] = player.lineupName;
    }
    if (draft.xiComplete) {
      draft.phase = OfficialSedanLineupPhase.bench;
    }
    return draft;
  }

  /// Reprend les noms saisis à la main une fois l’effectif chargé.
  bool resolveUnmatched(SedanSquad squad) {
    if (squad.isEmpty) return false;
    var changed = _upgradeManuals(squad);

    bool absorb(String name, {required bool preferXi}) {
      final player = squad.matchLineupLabel(name);
      if (player == null) return false;
      cachedLineupNames[player.id] = player.lineupName;
      if (starterIds.contains(player.id) || benchIds.contains(player.id)) {
        return true;
      }
      if (preferXi && starterIds.length < xiSize) {
        starterIds.add(player.id);
        return true;
      }
      if (benchIds.length < benchMax) {
        benchIds.add(player.id);
        return true;
      }
      return false;
    }

    unmatchedStarters.removeWhere((name) {
      final hit = absorb(name, preferXi: true);
      if (hit) changed = true;
      return hit;
    });
    unmatchedBench.removeWhere((name) {
      final hit = absorb(name, preferXi: false);
      if (hit) changed = true;
      return hit;
    });
    if (xiComplete && phase == OfficialSedanLineupPhase.xi) {
      phase = OfficialSedanLineupPhase.bench;
      changed = true;
    }
    return changed;
  }

  bool isStarter(String playerId) => starterIds.contains(playerId);
  bool isBench(String playerId) => benchIds.contains(playerId);
  bool isPicked(String playerId) => isStarter(playerId) || isBench(playerId);

  bool get remainingXiLocked =>
      phase == OfficialSedanLineupPhase.xi && xiComplete;
  bool get remainingBenchLocked =>
      phase == OfficialSedanLineupPhase.bench && benchCount >= benchMax;

  /// Tape un joueur de l’effectif. Retourne false si le tap est ignoré.
  bool tapPlayer(SedanSquadPlayer player) {
    final id = player.id;
    if (id.isEmpty) return false;
    cachedLineupNames[id] = player.lineupName;

    if (phase == OfficialSedanLineupPhase.xi) {
      if (starterIds.contains(id)) {
        starterIds.remove(id);
        return true;
      }
      if (starterIds.length >= xiSize) return false;
      benchIds.remove(id);
      unmatchedStarters.removeWhere(
        (n) => n.trim().toLowerCase() == player.lineupName.toLowerCase(),
      );
      starterIds.add(id);
      if (starterIds.length >= xiSize) {
        phase = OfficialSedanLineupPhase.bench;
      }
      return true;
    }

    if (starterIds.contains(id)) {
      starterIds.remove(id);
      phase = OfficialSedanLineupPhase.xi;
      return true;
    }
    if (benchIds.contains(id)) {
      benchIds.remove(id);
      return true;
    }
    if (benchIds.length >= benchMax) return false;
    unmatchedBench.removeWhere(
      (n) => n.trim().toLowerCase() == player.lineupName.toLowerCase(),
    );
    benchIds.add(id);
    return true;
  }

  void dismissUnmatchedStarter(String name) {
    unmatchedStarters.remove(name);
  }

  void dismissUnmatchedBench(String name) {
    unmatchedBench.remove(name);
  }

  /// Joueur CSSA absent de l’effectif : un slot du XI (ou du banc si le XI est plein).
  ///
  /// N’écrit pas `app_config/sedan_squad`. [position] sert seulement à l’ordre
  /// GB → ATT de cette compo.
  bool addManualPlayer({
    required String name,
    int? number,
    String? position,
    SedanSquad? squad,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    final shirt = (number != null && number > 0) ? number : null;
    final label = shirt != null ? '$shirt $trimmed' : trimmed;
    if (normalizePlayerName(label).isEmpty) return false;
    if (_nameTaken(label, squad)) return false;
    final toXi = starterIds.length < xiSize;
    if (!toXi && benchIds.length >= benchMax) return false;
    _insertManual(label: label, toXi: toXi, position: position);
    if (xiComplete) phase = OfficialSedanLineupPhase.bench;
    return true;
  }

  bool containsName(String label, SedanSquad squad) => _nameTaken(label, squad);

  void removePicked(String id) {
    final wasStarter = starterIds.remove(id);
    benchIds.remove(id);
    if (isManualId(id)) manualPositions.remove(id);
    if (wasStarter && starterIds.length < xiSize) {
      phase = OfficialSedanLineupPhase.xi;
    }
  }

  void resetXi() {
    for (final id in starterIds) {
      if (isManualId(id)) manualPositions.remove(id);
    }
    starterIds.clear();
    unmatchedStarters.clear();
    phase = OfficialSedanLineupPhase.xi;
  }

  void resetAll() {
    starterIds.clear();
    benchIds.clear();
    unmatchedStarters.clear();
    unmatchedBench.clear();
    manualPositions.clear();
    phase = OfficialSedanLineupPhase.xi;
  }

  List<String> starterLineupNames(SedanSquad squad) {
    return _resolvedNames(
      starterIds,
      unmatchedStarters,
      _withManualPlayers(squad),
      xiSize,
    );
  }

  List<String> benchLineupNames(SedanSquad squad) {
    return _resolvedNames(
      benchIds,
      unmatchedBench,
      _withManualPlayers(squad),
      benchMax,
    );
  }

  bool _upgradeManuals(SedanSquad squad) {
    var changed = false;

    bool upgrade(List<String> ids) {
      var local = false;
      for (var i = 0; i < ids.length; i++) {
        final id = ids[i];
        if (!isManualId(id)) continue;
        final player = squad.playerByExactName(cachedLineupNames[id] ?? '');
        if (player == null) continue;
        manualPositions.remove(id);
        cachedLineupNames.remove(id);
        if (starterIds.contains(player.id) || benchIds.contains(player.id)) {
          ids.removeAt(i);
          i--;
          local = true;
          continue;
        }
        ids[i] = player.id;
        cachedLineupNames[player.id] = player.lineupName;
        local = true;
      }
      return local;
    }

    if (upgrade(starterIds)) changed = true;
    if (upgrade(benchIds)) changed = true;
    return changed;
  }

  bool _nameTaken(String label, [SedanSquad? squad]) {
    final needle = normalizePlayerName(label);
    if (needle.isEmpty) return false;
    bool same(String raw) => normalizePlayerName(raw) == needle;
    for (final id in [...starterIds, ...benchIds]) {
      final live = squad?.byId(id)?.lineupName;
      if (same(live ?? cachedLineupNames[id] ?? '')) return true;
    }
    return unmatchedStarters.any(same) || unmatchedBench.any(same);
  }

  void _insertManual({
    required String label,
    required bool toXi,
    String? position,
  }) {
    final trimmed = label.trim();
    final id = _allocManualId(trimmed);
    cachedLineupNames[id] = trimmed;
    final pos = SedanSquadPositions.normalize(position);
    if (SedanSquadPositions.order.contains(pos)) {
      manualPositions[id] = pos;
    }
    if (toXi) {
      starterIds.add(id);
    } else {
      benchIds.add(id);
    }
    final needle = normalizePlayerName(trimmed);
    if (needle.isEmpty) return;
    bool same(String raw) => normalizePlayerName(raw) == needle;
    unmatchedStarters.removeWhere(same);
    unmatchedBench.removeWhere(same);
  }

  String _allocManualId(String label) {
    final slug = normalizePlayerName(label).replaceAll(' ', '_');
    final base = slug.isEmpty ? 'joueur' : slug;
    var id = '$manualPrefix$base';
    var n = 2;
    while (starterIds.contains(id) || benchIds.contains(id)) {
      id = '$manualPrefix${base}_$n';
      n++;
    }
    return id;
  }

  SedanSquad _withManualPlayers(SedanSquad squad) {
    final extras = <SedanSquadPlayer>[];
    for (final id in [...starterIds, ...benchIds]) {
      if (!isManualId(id) || squad.byId(id) != null) continue;
      final label = (cachedLineupNames[id] ?? '').trim();
      if (label.isEmpty) continue;
      final base = SedanSquad.placeholderFromLabel(label);
      if (base.name.trim().isEmpty) continue;
      extras.add(
        SedanSquadPlayer(
          id: id,
          name: base.name,
          number: base.number,
          position: manualPositions[id],
        ),
      );
    }
    if (extras.isEmpty) return squad;
    return SedanSquad(players: [...squad.players, ...extras]);
  }

  List<String> _resolvedNames(
    List<String> ids,
    List<String> unmatched,
    SedanSquad squad,
    int cap,
  ) {
    final names = <String>[];
    for (final id in ids) {
      final live = squad.byId(id)?.lineupName;
      final cached = cachedLineupNames[id];
      final name = (live ?? cached)?.trim() ?? '';
      if (name.isNotEmpty) names.add(name);
    }
    for (final extra in unmatched) {
      final n = extra.trim();
      if (n.isNotEmpty) names.add(n);
    }
    final sorted = squad.isEmpty ? names : squad.sortLineupLabels(names);
    if (sorted.length <= cap) return sorted;
    return sorted.sublist(0, cap);
  }
}

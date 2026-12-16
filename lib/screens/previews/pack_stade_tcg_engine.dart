import 'dart:math' as math;

/// Moteur TCG preview (local) — drop, pity, doublons → poussière, fenêtre match.
/// Craft retiré pour l’instant ; poussière gardée pour une future boutique.
enum TcgRarity { common, rare, epic, legendary }

extension TcgRarityX on TcgRarity {
  String get label => switch (this) {
        TcgRarity.common => 'Commun',
        TcgRarity.rare => 'Rare',
        TcgRarity.epic => 'Épique',
        TcgRarity.legendary => 'Légendaire',
      };

  /// Poussière si doublon.
  int get duplicateDust => switch (this) {
        TcgRarity.common => 10,
        TcgRarity.rare => 40,
        TcgRarity.epic => 120,
        TcgRarity.legendary => 400,
      };

  /// Coût craft pour obtenir cette rareté (carte manquante).
  int get craftCost => switch (this) {
        TcgRarity.common => 80,
        TcgRarity.rare => 280,
        TcgRarity.epic => 900,
        TcgRarity.legendary => 2800,
      };
}

class TcgCardDef {
  final String id;
  final String title;
  final String subtitle;
  final TcgRarity rarity;
  final int iconCodePoint;

  const TcgCardDef({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.rarity,
    required this.iconCodePoint,
  });
}

class TcgOwnedCard {
  final String id;
  final DateTime obtainedAt;
  final int count;

  const TcgOwnedCard({
    required this.id,
    required this.obtainedAt,
    this.count = 1,
  });

  TcgOwnedCard copyWith({DateTime? obtainedAt, int? count}) => TcgOwnedCard(
        id: id,
        obtainedAt: obtainedAt ?? this.obtainedAt,
        count: count ?? this.count,
      );
}

class TcgCardPull {
  final TcgCardDef def;
  final bool isNew;
  final int dustGained;

  const TcgCardPull({
    required this.def,
    required this.isNew,
    required this.dustGained,
  });
}

class TcgPackResult {
  final List<TcgCardPull> pulls;
  final int dustGained;
  final bool hardPityUsed;
  final bool softPityActive;

  const TcgPackResult({
    required this.pulls,
    required this.dustGained,
    required this.hardPityUsed,
    required this.softPityActive,
  });
}

class TcgPlayerState {
  final Map<String, TcgOwnedCard> owned;
  final int dust;
  final int packsSinceRare;
  final int packsSinceLegendary;
  final Set<String> openedMatchIds;
  final String setId;
  final String setTitle;

  const TcgPlayerState({
    required this.owned,
    required this.dust,
    required this.packsSinceRare,
    required this.packsSinceLegendary,
    required this.openedMatchIds,
    required this.setId,
    required this.setTitle,
  });

  factory TcgPlayerState.fresh() => const TcgPlayerState(
        owned: {},
        dust: 0,
        packsSinceRare: 0,
        packsSinceLegendary: 0,
        openedMatchIds: {},
        setId: 'saison_2026_27',
        setTitle: 'Saison 2026-27',
      );

  int get setOwnedCount =>
      owned.keys.where((id) => tcgCatalog.any((c) => c.id == id)).length;

  int get setTotalCount => tcgCatalog.length;

  bool owns(String id) => owned.containsKey(id);

  TcgPlayerState copyWith({
    Map<String, TcgOwnedCard>? owned,
    int? dust,
    int? packsSinceRare,
    int? packsSinceLegendary,
    Set<String>? openedMatchIds,
  }) =>
      TcgPlayerState(
        owned: owned ?? this.owned,
        dust: dust ?? this.dust,
        packsSinceRare: packsSinceRare ?? this.packsSinceRare,
        packsSinceLegendary:
            packsSinceLegendary ?? this.packsSinceLegendary,
        openedMatchIds: openedMatchIds ?? this.openedMatchIds,
        setId: setId,
        setTitle: setTitle,
      );
}

/// Fenêtre pack stade : [kickoff - 1h30] → [kickoff + 2h].
bool tcgPackWindowOpen({
  required DateTime kickoff,
  required DateTime now,
}) {
  final start = kickoff.subtract(const Duration(hours: 1, minutes: 30));
  final end = kickoff.add(const Duration(hours: 2));
  return !now.isBefore(start) && !now.isAfter(end);
}

String tcgPackWindowLabel({
  required DateTime kickoff,
  required DateTime now,
}) {
  final start = kickoff.subtract(const Duration(hours: 1, minutes: 30));
  final end = kickoff.add(const Duration(hours: 2));
  if (now.isBefore(start)) {
    final d = start.difference(now);
    return 'Ouvre dans ${_fmtDur(d)}';
  }
  if (now.isAfter(end)) return 'Fenêtre fermée (H+2h)';
  final left = end.difference(now);
  return 'Encore ${_fmtDur(left)}';
}

String _fmtDur(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}';
  return '${m} min';
}

/// Drop 70/22/7/1 + soft pity (rare+) + hard pity rare à N packs secs.
class TcgDropEngine {
  static const commonWeight = 70;
  static const rareWeight = 22;
  static const epicWeight = 7;
  static const legendaryWeight = 1;

  /// Soft pity : à partir de ce nb de packs sans rare, boost rare+.
  static const softPityStart = 4;

  /// Hard pity : au N-ième pack sans rare, force ≥ rare sur 1 carte.
  static const hardPityAt = 8;

  static const cardsPerPack = 3;

  final math.Random _rng;

  TcgDropEngine([math.Random? rng]) : _rng = rng ?? math.Random();

  /// Probabilités effectives rare+ (pour UI debug).
  ({int common, int rare, int epic, int legendary}) weightsFor({
    required int packsSinceRare,
  }) {
    var c = commonWeight;
    var r = rareWeight;
    var e = epicWeight;
    var l = legendaryWeight;
    if (packsSinceRare >= softPityStart) {
      final steps = packsSinceRare - softPityStart + 1;
      final boost = (steps * 6).clamp(0, 36);
      c = (c - boost).clamp(20, 70);
      r = rareWeight + (boost * 0.55).round();
      e = epicWeight + (boost * 0.30).round();
      l = legendaryWeight + (boost * 0.15).round();
      final sum = c + r + e + l;
      // renormalize to ~100
      c = ((c * 100) / sum).round();
      r = ((r * 100) / sum).round();
      e = ((e * 100) / sum).round();
      l = 100 - c - r - e;
    }
    return (common: c, rare: r, epic: e, legendary: l);
  }

  TcgRarity rollRarity({
    required int packsSinceRare,
    bool forceAtLeastRare = false,
  }) {
    if (forceAtLeastRare) {
      final w = weightsFor(packsSinceRare: packsSinceRare);
      final pool = w.rare + w.epic + w.legendary;
      final roll = _rng.nextInt(pool);
      if (roll < w.legendary) return TcgRarity.legendary;
      if (roll < w.legendary + w.epic) return TcgRarity.epic;
      return TcgRarity.rare;
    }
    final w = weightsFor(packsSinceRare: packsSinceRare);
    final roll = _rng.nextInt(100);
    if (roll < w.legendary) return TcgRarity.legendary;
    if (roll < w.legendary + w.epic) return TcgRarity.epic;
    if (roll < w.legendary + w.epic + w.rare) return TcgRarity.rare;
    return TcgRarity.common;
  }

  TcgCardDef pickCard(TcgRarity rarity) {
    final pool = tcgCatalog.where((c) => c.rarity == rarity).toList();
    if (pool.isEmpty) return tcgCatalog.first;
    return pool[_rng.nextInt(pool.length)];
  }

  /// Ouvre un pack et met à jour l’état joueur.
  ({TcgPackResult result, TcgPlayerState state}) openPack({
    required TcgPlayerState state,
    required String matchId,
  }) {
    if (state.openedMatchIds.contains(matchId)) {
      throw StateError('pack_already_opened');
    }

    final soft = state.packsSinceRare >= softPityStart;
    final hard = state.packsSinceRare + 1 >= hardPityAt;
    var forceRareSlot = hard ? _rng.nextInt(cardsPerPack) : -1;

    final pulls = <TcgCardPull>[];
    var dust = 0;
    var gotRarePlus = false;
    var gotLegendary = false;
    final owned = Map<String, TcgOwnedCard>.from(state.owned);
    final now = DateTime.now();

    for (var i = 0; i < cardsPerPack; i++) {
      final rarity = rollRarity(
        packsSinceRare: state.packsSinceRare,
        forceAtLeastRare: i == forceRareSlot,
      );
      if (rarity.index >= TcgRarity.rare.index) gotRarePlus = true;
      if (rarity == TcgRarity.legendary) gotLegendary = true;

      final def = pickCard(rarity);
      final isNew = !owned.containsKey(def.id);
      final gain = isNew ? 0 : def.rarity.duplicateDust;
      dust += gain;
      if (isNew) {
        owned[def.id] = TcgOwnedCard(id: def.id, obtainedAt: now, count: 1);
      } else {
        final prev = owned[def.id]!;
        owned[def.id] = prev.copyWith(count: prev.count + 1);
      }
      pulls.add(TcgCardPull(def: def, isNew: isNew, dustGained: gain));
    }

    final opened = {...state.openedMatchIds, matchId};
    final next = state.copyWith(
      owned: owned,
      dust: state.dust + dust,
      packsSinceRare: gotRarePlus ? 0 : state.packsSinceRare + 1,
      packsSinceLegendary:
          gotLegendary ? 0 : state.packsSinceLegendary + 1,
      openedMatchIds: opened,
    );

    return (
      result: TcgPackResult(
        pulls: pulls,
        dustGained: dust,
        hardPityUsed: hard,
        softPityActive: soft,
      ),
      state: next,
    );
  }

  /// Craft une carte manquante du set (coût poussière).
  TcgPlayerState craft({
    required TcgPlayerState state,
    required String cardId,
  }) {
    TcgCardDef? def;
    for (final c in tcgCatalog) {
      if (c.id == cardId) {
        def = c;
        break;
      }
    }
    if (def == null) throw StateError('unknown_card');
    if (state.owns(cardId)) throw StateError('already_owned');
    final cost = def.rarity.craftCost;
    if (state.dust < cost) throw StateError('not_enough_dust');
    final owned = Map<String, TcgOwnedCard>.from(state.owned);
    owned[cardId] = TcgOwnedCard(
      id: cardId,
      obtainedAt: DateTime.now(),
      count: 1,
    );
    return state.copyWith(owned: owned, dust: state.dust - cost);
  }
}

const tcgCatalog = <TcgCardDef>[
  TcgCardDef(
    id: 'cam_dvcr',
    title: 'Affiche Sedan',
    subtitle: 'Journée 12 · Charleville',
    rarity: TcgRarity.rare,
    iconCodePoint: 0xe04b,
  ),
  TcgCardDef(
    id: 'tribune',
    title: 'Yanis Marionne',
    subtitle: 'J6 · Sedan vs Uckange',
    rarity: TcgRarity.common,
    iconCodePoint: 0xf3e5,
  ),
  TcgCardDef(
    id: 'buteur',
    title: 'Écrasez-les !',
    subtitle: 'J8 · Neuvillette Jamin vs Sedan',
    rarity: TcgRarity.epic,
    iconCodePoint: 0xe55b,
  ),
  TcgCardDef(
    id: 'xi_legend',
    title: '7ème Tour CDF',
    subtitle: 'Sedan vs Bourges · Dugauguez',
    rarity: TcgRarity.legendary,
    iconCodePoint: 0xe3e5,
  ),
  TcgCardDef(
    id: 'micro_radio',
    title: 'Affiche Bogny',
    subtitle: 'Journée 7 · FC Bogny vs Sedan',
    rarity: TcgRarity.rare,
    iconCodePoint: 0xe029,
  ),
  TcgCardDef(
    id: 'capitaine',
    title: 'Capitaine',
    subtitle: 'Brassard or',
    rarity: TcgRarity.epic,
    iconCodePoint: 0xe53e,
  ),
  TcgCardDef(
    id: 'carton_vert',
    title: 'Halloween Dugauguez',
    subtitle: 'J9 · Sedan vs Amnéville',
    rarity: TcgRarity.common,
    iconCodePoint: 0xe41d,
  ),
  TcgCardDef(
    id: 'nuit_stade',
    title: '8ème Tour CDF',
    subtitle: 'Cosne vs Sedan · Raphaël Giraux',
    rarity: TcgRarity.legendary,
    iconCodePoint: 0xf00d,
  ),
  TcgCardDef(
    id: 'replay_tv',
    title: 'CDF vs Christo',
    subtitle: '110e édition · 26 sept.',
    rarity: TcgRarity.rare,
    iconCodePoint: 0xe037,
  ),
  TcgCardDef(
    id: 'drapeau',
    title: 'Au Suivant',
    subtitle: 'J5 · Thionville vs Sedan',
    rarity: TcgRarity.common,
    iconCodePoint: 0xe153,
  ),
  TcgCardDef(
    id: 'lamblot',
    title: 'Mathéo Lamblot',
    subtitle: 'J3 · Homme du match · CSSA–CFC',
    rarity: TcgRarity.common,
    iconCodePoint: 0xe029,
  ),
  TcgCardDef(
    id: 'reims2',
    title: 'Sedan vs Reims 2',
    subtitle: '12ème journée · 6 déc.',
    rarity: TcgRarity.legendary,
    iconCodePoint: 0xe3e5,
  ),
  TcgCardDef(
    id: 'adam',
    title: 'Adam Cadreur',
    subtitle: 'J2 · Sedan vs Hettange',
    rarity: TcgRarity.common,
    iconCodePoint: 0xe04b,
  ),
  TcgCardDef(
    id: 'masson',
    title: 'Julien Masson',
    subtitle: 'J1 · Marnaval vs Sedan',
    rarity: TcgRarity.common,
    iconCodePoint: 0xe55b,
  ),
];

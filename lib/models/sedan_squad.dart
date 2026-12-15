import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/player_name_normalize.dart';

/// Équipe sénior CSSA (site club : effectifs `#r1` / `#r2`).
enum SedanSquadTeam {
  r1,
  r2;

  String get label => switch (this) {
        SedanSquadTeam.r1 => 'R1',
        SedanSquadTeam.r2 => 'R2',
      };

  String get firestoreDocId => switch (this) {
        SedanSquadTeam.r1 => SedanSquad.firestoreDocId,
        SedanSquadTeam.r2 => SedanSquad.firestoreDocIdR2,
      };

  String get storageFolder => switch (this) {
        SedanSquadTeam.r1 => SedanSquad.storageFolder,
        SedanSquadTeam.r2 => SedanSquad.storageFolderR2,
      };

  String get effectifsAnchorUrl => switch (this) {
        SedanSquadTeam.r1 => SedanSquad.effectifsUrlR1,
        SedanSquadTeam.r2 => SedanSquad.effectifsUrlR2,
      };

  static SedanSquadTeam? tryParse(String? raw) {
    final t = (raw ?? '').trim().toLowerCase();
    return switch (t) {
      'r1' || '1' || 'senior' || 'seniors' => SedanSquadTeam.r1,
      'r2' || '2' || 'reserve' || 'réserve' => SedanSquadTeam.r2,
      _ => null,
    };
  }
}

/// Rôle dans l’effectif club (`player` joueur, `coach` staff / entraîneur).
enum SedanSquadRole {
  player,
  coach;

  static SedanSquadRole parse(String? raw, {String? position}) {
    final t = (raw ?? '').trim().toLowerCase();
    if (t == 'coach' ||
        t == 'staff' ||
        t == 'entraineur' ||
        t == 'entraîneur') {
      return SedanSquadRole.coach;
    }
    if (SedanSquadPositions.isStaffPosition(position)) {
      return SedanSquadRole.coach;
    }
    return SedanSquadRole.player;
  }
}

/// Joueur / coach de l'effectif Sedan — `app_config/sedan_squad` (R1) ou
/// `app_config/sedan_squad_r2`.
class SedanSquadPlayer {
  final String id;
  final String name;
  final int? number;
  final String? position;
  /// Portrait optionnel (Storage `sedan_squad/` / `sedan_squad_r2/` ou URL admin).
  final String? photoUrl;
  /// Slug site club (`r1-yanis-maronne`) — fusion sync cs-sedan.fr.
  final String? sourceSlug;
  /// Ajout manuel (live / admin) : conservé si absent du site.
  final bool manual;
  /// `player` (défaut) ou `coach` (entraîneur / staff technique).
  final SedanSquadRole role;

  const SedanSquadPlayer({
    required this.id,
    required this.name,
    this.number,
    this.position,
    this.photoUrl,
    this.sourceSlug,
    this.manual = false,
    this.role = SedanSquadRole.player,
  });

  bool get hasPhoto {
    final u = photoUrl?.trim();
    return u != null && u.isNotEmpty;
  }

  bool get isCoach => role == SedanSquadRole.coach;

  factory SedanSquadPlayer.fromMap(Map<String, dynamic>? raw) {
    final m = raw ?? const <String, dynamic>{};
    final numRaw = m['number'];
    int? number;
    if (numRaw is num) {
      number = numRaw.toInt();
    } else if (numRaw is String) {
      number = int.tryParse(numRaw.trim());
    }
    final pos = (m['position'] ?? '').toString().trim();
    final photo = (m['photoUrl'] ?? m['photo'] ?? '').toString().trim();
    final slug = (m['sourceSlug'] ?? m['slug'] ?? '').toString().trim();
    final role = SedanSquadRole.parse(
      (m['role'] ?? '').toString(),
      position: pos,
    );
    return SedanSquadPlayer(
      id: (m['id'] ?? '').toString().trim(),
      name: (m['name'] ?? '').toString().trim(),
      number: (number != null && number > 0) ? number : null,
      position: pos.isEmpty ? null : pos,
      photoUrl: photo.isEmpty ? null : photo,
      sourceSlug: slug.isEmpty ? null : slug,
      manual: m['manual'] == true,
      role: role,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        if (number != null) 'number': number,
        if (position != null && position!.isNotEmpty) 'position': position,
        if (photoUrl != null && photoUrl!.trim().isNotEmpty)
          'photoUrl': photoUrl!.trim(),
        if (sourceSlug != null && sourceSlug!.trim().isNotEmpty)
          'sourceSlug': sourceSlug!.trim(),
        if (manual) 'manual': true,
        if (role == SedanSquadRole.coach) 'role': 'coach',
      };

  SedanSquadPlayer copyWith({
    String? name,
    int? number,
    String? position,
    String? photoUrl,
    String? sourceSlug,
    bool? manual,
    SedanSquadRole? role,
  }) {
    return SedanSquadPlayer(
      id: id,
      name: name ?? this.name,
      number: number ?? this.number,
      position: position ?? this.position,
      photoUrl: photoUrl ?? this.photoUrl,
      sourceSlug: sourceSlug ?? this.sourceSlug,
      manual: manual ?? this.manual,
      role: role ?? this.role,
    );
  }

  bool get isValid => id.isNotEmpty && name.isNotEmpty;

  /// Libellé admin / picker : « 9 Dupont · ATT » / « Coach · Entraîneur ».
  String get displayLabel {
    final buf = StringBuffer();
    if (number != null) buf.write('$number ');
    buf.write(name);
    if (isCoach) {
      buf.write(' · ${position ?? 'Entraîneur'}');
    } else if (position != null && position!.isNotEmpty) {
      buf.write(' · $position');
    }
    return buf.toString();
  }

  /// Nom pour composition / faits de jeu (numéro optionnel devant).
  String get lineupName {
    if (number != null) return '$number $name';
    return name;
  }
}

/// Postes effectif / XI probable — ordre d’affichage.
class SedanSquadPositions {
  static const order = ['GB', 'DEF', 'MIL', 'ATT', 'ENT'];

  static const labels = {
    'GB': 'Gardiens',
    'DEF': 'Défenseurs',
    'MIL': 'Milieux',
    'ATT': 'Attaquants',
    'ENT': 'Staff technique',
  };

  static String normalize(String? pos) => (pos ?? '').trim().toUpperCase();

  static bool isStaffPosition(String? pos) {
    final key = normalize(pos);
    if (key.isEmpty) return false;
    if (const {'GB', 'DEF', 'MIL', 'ATT'}.contains(key)) return false;
    if (const {
      'ENT',
      'COACH',
      'STAFF',
      'DT',
      'PREP',
      'KINE',
      'ADJ',
      'ADJOINT',
      'ENTRAINEUR',
      'ENTRAÎNEUR',
      'COACHING',
    }.contains(key)) {
      return true;
    }
    final lower = (pos ?? '').trim().toLowerCase();
    return RegExp(
      r'entra[iî]neur|coach|pr[eé]parateur|kin[eé]|dirigeant|'
      r'staff|team\s*manager|logistique|recrutement',
      caseSensitive: false,
    ).hasMatch(lower);
  }

  static int rank(String? pos, {SedanSquadRole role = SedanSquadRole.player}) {
    if (role == SedanSquadRole.coach || isStaffPosition(pos)) {
      return order.indexOf('ENT');
    }
    final i = order.indexOf(normalize(pos));
    return i < 0 ? order.length : i;
  }

  static String groupLabel(
    String? pos, {
    SedanSquadRole role = SedanSquadRole.player,
  }) {
    if (role == SedanSquadRole.coach || isStaffPosition(pos)) {
      return labels['ENT']!;
    }
    final key = normalize(pos);
    return labels[key] ?? 'Autres';
  }
}

/// Effectif CSSA — R1 `app_config/sedan_squad`, R2 `app_config/sedan_squad_r2`.
class SedanSquad {
  static const String firestoreDocId = 'sedan_squad';
  static const String firestoreDocIdR2 = 'sedan_squad_r2';
  static const String storageFolder = 'sedan_squad';
  static const String storageFolderR2 = 'sedan_squad_r2';
  static const String effectifsUrl = 'https://cs-sedan.fr/effectifs';
  static const String effectifsUrlR1 = 'https://cs-sedan.fr/effectifs#r1';
  static const String effectifsUrlR2 = 'https://cs-sedan.fr/effectifs#r2';

  final List<SedanSquadPlayer> players;
  final DateTime? updatedAt;
  final DateTime? syncedAt;
  final SedanSquadTeam team;
  final String? source;

  const SedanSquad({
    this.players = const [],
    this.updatedAt,
    this.syncedAt,
    this.team = SedanSquadTeam.r1,
    this.source,
  });

  static const SedanSquad empty = SedanSquad();

  bool get isEmpty => players.isEmpty;

  List<SedanSquadPlayer> get sortedByPosition {
    final list = [...players];
    list.sort(_compareByPositionThenNumber);
    return list;
  }

  List<SedanSquadPlayer> get coaches =>
      players.where((p) => p.isCoach).toList(growable: false);

  List<SedanSquadPlayer> get fieldPlayers =>
      players.where((p) => !p.isCoach).toList(growable: false);

  /// Groupes GB → DEF → MIL → ATT → Staff → Autres (sections vides omises).
  List<(String label, List<SedanSquadPlayer> players)> groupedByPosition() {
    final buckets = <String, List<SedanSquadPlayer>>{
      for (final k in SedanSquadPositions.order) k: [],
      '_': [],
    };
    for (final p in sortedByPosition) {
      if (p.isCoach || SedanSquadPositions.isStaffPosition(p.position)) {
        buckets['ENT']!.add(p);
        continue;
      }
      final key = SedanSquadPositions.normalize(p.position);
      if (buckets.containsKey(key)) {
        buckets[key]!.add(p);
      } else {
        buckets['_']!.add(p);
      }
    }
    final out = <(String, List<SedanSquadPlayer>)>[];
    for (final k in SedanSquadPositions.order) {
      final group = buckets[k]!;
      if (group.isEmpty) continue;
      out.add((SedanSquadPositions.labels[k]!, group));
    }
    if (buckets['_']!.isNotEmpty) {
      out.add(('Autres', buckets['_']!));
    }
    return out;
  }

  SedanSquadPlayer? matchLineupLabel(String raw, {String? playerId}) {
    final id = (playerId ?? '').trim();
    if (id.isNotEmpty) {
      final hit = byId(id);
      if (hit != null) return hit;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final names = [for (final p in players) p.name];
    final hits = matchPlayerNames(predicted: [trimmed], official: names);
    if (hits.length == 1) {
      final idx = hits.first.officialIndex;
      if (idx >= 0 && idx < players.length) return players[idx];
    }
    return null;
  }

  /// Nom exact (numéro ignoré), sans ressemblance floue.
  SedanSquadPlayer? playerByExactName(String raw) {
    final needle = normalizePlayerName(raw);
    if (needle.isEmpty) return null;
    SedanSquadPlayer? found;
    for (final p in players) {
      if (normalizePlayerName(p.name) != needle) continue;
      if (found != null && found.id != p.id) return null;
      found = p;
    }
    return found;
  }

  /// Vote Homme du match / portrait : **côté Sedan uniquement**.
  ///
  /// Sans [sedanSide], on ne cherche pas dans l’effectif (évite de coller
  /// la photo d’un n°9 CSSA sur le n°9 adverse).
  ///
  /// Ordre : `playerId` → [matchLineupLabel] (noms / n°) → alias OCR
  /// (Ngabakoto / Nbadogot) + nom de famille unique / flou.
  SedanSquadPlayer? matchVoteLabel(
    String raw, {
    bool sedanSide = false,
    String? playerId,
  }) {
    if (!sedanSide) return null;
    final id = (playerId ?? '').trim();
    if (id.isNotEmpty) {
      final hit = byId(id);
      if (hit != null) return hit;
    }
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final direct = matchLineupLabel(trimmed);
    if (direct != null) return direct;

    final nameNorm = normalizePlayerNameWithAliases(trimmed);
    if (nameNorm.length < 3) return null;
    final predLast = lastNameToken(nameNorm);
    if (predLast.length < 3) return null;

    SedanSquadPlayer? found;
    for (final p in players) {
      final pn = normalizePlayerNameWithAliases(p.name);
      if (pn.isEmpty) continue;
      final oLast = lastNameToken(pn);
      final hit = pn == nameNorm ||
          oLast == predLast ||
          lastNamesResemble(predLast, oLast) ||
          pn.endsWith(predLast) ||
          pn.split(' ').contains(predLast);
      if (!hit) continue;
      if (found != null && found.id != p.id) return null;
      found = p;
    }
    return found;
  }

  /// Disque sans photo : numéro + nom extraits d’un libellé « 9 Koffi ».
  static SedanSquadPlayer placeholderFromLabel(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const SedanSquadPlayer(id: '', name: '');
    }
    final numMatch = RegExp(r'^(\d{1,3})\b').firstMatch(trimmed);
    var name = trimmed;
    int? number;
    if (numMatch != null) {
      number = int.tryParse(numMatch.group(1)!);
      final rest = trimmed.substring(numMatch.end).trim();
      if (rest.isNotEmpty) name = rest;
    }
    return SedanSquadPlayer(
      id: '',
      name: name,
      number: (number != null && number > 0) ? number : null,
    );
  }

  SedanSquadPlayer faceForVoteLabel(
    String raw, {
    String? playerId,
  }) {
    return matchVoteLabel(
          raw,
          sedanSide: true,
          playerId: playerId,
        ) ??
        placeholderFromLabel(raw);
  }

  List<String> sortLineupLabels(List<String> labels) {
    final tagged = [
      for (final raw in labels)
        (raw, SedanSquadPositions.rank(matchLineupLabel(raw)?.position)),
    ];
    tagged.sort((a, b) {
      final c = a.$2.compareTo(b.$2);
      if (c != 0) return c;
      return a.$1.toLowerCase().compareTo(b.$1.toLowerCase());
    });
    return [for (final e in tagged) e.$1];
  }

  static int _compareByPositionThenNumber(
    SedanSquadPlayer a,
    SedanSquadPlayer b,
  ) {
    final c = SedanSquadPositions.rank(a.position, role: a.role)
        .compareTo(SedanSquadPositions.rank(b.position, role: b.role));
    if (c != 0) return c;
    final na = a.number ?? 999;
    final nb = b.number ?? 999;
    if (na != nb) return na.compareTo(nb);
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  SedanSquadPlayer? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  factory SedanSquad.fromMap(
    Map<String, dynamic>? d, {
    SedanSquadTeam fallbackTeam = SedanSquadTeam.r1,
  }) {
    if (d == null || d.isEmpty) {
      return SedanSquad(team: fallbackTeam);
    }
    final raw = d['players'];
    final players = <SedanSquadPlayer>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final p = SedanSquadPlayer.fromMap(Map<String, dynamic>.from(item));
          if (p.isValid) players.add(p);
        }
      }
    }
    players.sort(_compareByPositionThenNumber);
    DateTime? updatedAt;
    final ts = d['updatedAt'];
    if (ts is Timestamp) updatedAt = ts.toDate();
    DateTime? syncedAt;
    final syncTs = d['syncedAt'];
    if (syncTs is Timestamp) syncedAt = syncTs.toDate();
    final team = SedanSquadTeam.tryParse(d['team']?.toString()) ?? fallbackTeam;
    final source = (d['source'] ?? '').toString().trim();
    return SedanSquad(
      players: players,
      updatedAt: updatedAt,
      syncedAt: syncedAt,
      team: team,
      source: source.isEmpty ? null : source,
    );
  }

  Map<String, dynamic> toFirestoreMap() => {
        'players': players.map((p) => p.toMap()).toList(),
        'team': team.name,
        'updatedAt': FieldValue.serverTimestamp(),
        if (source != null && source!.isNotEmpty) 'source': source,
        if (syncedAt != null) 'syncedAt': Timestamp.fromDate(syncedAt!),
      };
}

import 'package:cloud_firestore/cloud_firestore.dart';

import 'match_lineup.dart';
import 'match_model.dart';
import 'match_stats_schema.dart';
import 'sedan_squad.dart';
import '../utils/match_calendar_filter.dart';
import '../utils/match_competition.dart';
import '../utils/player_name_normalize.dart';

/// Périmètre d’agrégation du récap (jamais mélangé entre eux).
enum SeasonRecapScope {
  /// Championnat Régional 1 — collection `matches`.
  r1,

  /// Championnat Régional 2 / réserve — `matches_r2` (+ fiches R2 éventuelles).
  r2,

  /// Coupes (CDF, Grand Est…) — fiches coupe des deux collections.
  cups,
}

extension SeasonRecapScopeX on SeasonRecapScope {
  String get label => switch (this) {
        SeasonRecapScope.r1 => 'R1',
        SeasonRecapScope.r2 => 'R2',
        SeasonRecapScope.cups => 'Coupes',
      };

  String get longLabel => switch (this) {
        SeasonRecapScope.r1 => 'Régional 1',
        SeasonRecapScope.r2 => 'Régional 2',
        SeasonRecapScope.cups => 'Coupes',
      };

  /// R2 : cartes match seulement. R1 et Coupes gardent les classements.
  bool get showsSeasonBoards => this != SeasonRecapScope.r2;
}

/// Palmarès saison : notes, HDM, buteurs / cartons Sedan, récaps par match.
class SeasonPalmares {
  const SeasonPalmares({
    required this.seasonLabel,
    required this.scope,
    required this.averageNote,
    required this.ratedMatchCount,
    required this.hdm,
    required this.noteHistory,
    this.scorers = const [],
    this.assists = const [],
    this.yellowCards = const [],
    this.redCards = const [],
    this.matchRecaps = const [],
  });

  final String seasonLabel;
  final SeasonRecapScope scope;
  final double? averageNote;
  final int ratedMatchCount;
  final List<HdmPlayerTally> hdm;
  final List<RatedMatchRow> noteHistory;
  final List<PlayerStatTally> scorers;
  final List<PlayerStatTally> assists;
  final List<PlayerStatTally> yellowCards;
  final List<PlayerStatTally> redCards;
  final List<MatchRecapRow> matchRecaps;

  bool get isEmpty =>
      hdm.isEmpty &&
      ratedMatchCount == 0 &&
      scorers.isEmpty &&
      assists.isEmpty &&
      yellowCards.isEmpty &&
      redCards.isEmpty &&
      matchRecaps.isEmpty;

  String get averageNoteLabel {
    final avg = averageNote;
    if (avg == null) return '—';
    return formatClubNote(avg);
  }

  /// Agrège uniquement les docs qui passent [scope] + filtre saison calendrier.
  static SeasonPalmares fromMatchDocs({
    required String seasonLabel,
    required Iterable<SeasonPalmaresMatchDoc> docs,
    SeasonRecapScope scope = SeasonRecapScope.r1,
    SedanSquad squad = SedanSquad.empty,
  }) {
    final seasonMatches = <SeasonPalmaresMatchDoc>[];
    for (final doc in docs) {
      final match = doc.toMatchModel();
      if (match == null) continue;
      if (!MatchCalendarFilter.visibleInAppCalendar(
        match,
        displaySeason: seasonLabel,
        activeSeasonLabel: seasonLabel,
      )) {
        continue;
      }
      if (!matchesRecapScope(match, scope, fromR2: doc.fromR2)) continue;
      seasonMatches.add(doc.copyWith(match: match));
    }

    seasonMatches.sort((a, b) => b.match!.date.compareTo(a.match!.date));

    final noteRows = <RatedMatchRow>[];
    var noteSum = 0.0;
    for (final doc in seasonMatches) {
      final rating = doc.rating;
      if (rating == null) continue;
      noteRows.add(
        RatedMatchRow(
          matchId: doc.id,
          date: doc.match!.date,
          fixtureLabel: fixtureLabelFor(doc.match!),
          average: rating.$1,
          totalVotes: rating.$2,
        ),
      );
      noteSum += rating.$1;
    }

    final club = _sedanClubMark(seasonMatches);

    final hdmByKey = <String, _HdmAcc>{};
    for (final doc in seasonMatches) {
      final name = doc.hdmName;
      if (name.isEmpty) continue;
      final lineups = MatchLineups.fromDoc(doc.data);
      if (isRecapStaffSubject(
        name,
        lineups: lineups,
        squad: squad,
        playerId: doc.hdmPlayerId,
      )) {
        continue;
      }
      final key = _hdmKey(name);
      if (key.isEmpty) continue;
      final ref = HdmMatchRef(
        matchId: doc.id,
        date: doc.match!.date,
        fixtureLabel: fixtureLabelFor(doc.match!),
      );
      final photo = resolveRecapPlayerPhoto(
        name,
        squad: squad,
        playerId: doc.hdmPlayerId,
        explicitUrl: doc.hdmPlayerPhoto,
      );
      final mark = _clubMarkForHdm(doc, fallback: club);
      final bucket = _resolvePlayerBucket(hdmByKey, key);
      final acc = hdmByKey[bucket];
      if (acc == null) {
        hdmByKey[bucket] = _HdmAcc(
          displayName: name,
          matches: [ref],
          photoUrl: photo,
          crestUrl: mark.crestUrl,
          clubName: mark.clubName,
        );
      } else {
        acc.matches.add(ref);
        acc.displayName = _preferredPlayerLabel(acc.displayName, name);
        if ((acc.photoUrl == null || acc.photoUrl!.isEmpty) &&
            photo != null &&
            photo.isNotEmpty) {
          acc.photoUrl = photo;
        }
        if ((acc.crestUrl == null || acc.crestUrl!.isEmpty) &&
            mark.crestUrl != null) {
          acc.crestUrl = mark.crestUrl;
          acc.clubName = mark.clubName;
        }
        _rekeyPlayerBucket(hdmByKey, bucket, key, acc);
      }
    }

    final hdm = hdmByKey.values
        .map(
          (acc) => HdmPlayerTally(
            name: acc.displayName,
            count: acc.matches.length,
            matches: acc.matches,
            photoUrl: acc.photoUrl,
            crestUrl: acc.crestUrl,
            clubName: acc.clubName,
          ),
        )
        .toList()
      ..sort((a, b) {
        if (a.count != b.count) return b.count.compareTo(a.count);
        return b.matches.first.date.compareTo(a.matches.first.date);
      });

    final goalsAcc = <String, _StatAcc>{};
    final assistsAcc = <String, _StatAcc>{};
    final yellowAcc = <String, _StatAcc>{};
    final redAcc = <String, _StatAcc>{};
    final matchRecaps = <MatchRecapRow>[];

    for (final doc in seasonMatches) {
      final m = doc.match!;
      final lineups = MatchLineups.fromDoc(doc.data);
      final rawEvents = MatchStatsSchema.eventsFromMatchDoc(doc.data);
      final events = [
        for (final e in rawEvents)
          if (_eventCountsForBoards(e, lineups, squad)) e,
      ];
      final facts = MatchStatsSchema.sedanPlayerFacts(events, m.team1, m.team2);
      final sedanScorers = <String>[];
      String? photoOf(String playerName) => resolveRecapPlayerPhoto(
            playerName,
            squad: squad,
            playerId: _playerIdOnEvents(rawEvents, playerName),
            explicitUrl: _photoOnEvents(rawEvents, playerName),
          );
      for (final entry in facts.entries) {
        final goals = entry.value['goals'] ?? 0;
        final yellow = entry.value['yellow'] ?? 0;
        final red = entry.value['red'] ?? 0;
        final photo = photoOf(entry.key);
        if (goals > 0) {
          _bump(goalsAcc, entry.key, goals, photoUrl: photo);
          sedanScorers.add(goals > 1 ? '${entry.key} ($goals)' : entry.key);
        }
        if (yellow > 0) _bump(yellowAcc, entry.key, yellow, photoUrl: photo);
        if (red > 0) _bump(redAcc, entry.key, red, photoUrl: photo);
      }
      for (final e in events) {
        if (!MatchStatsSchema.isSedanSideEvent(e, m.team1, m.team2)) continue;
        final type = MatchStatsSchema.normalizeGameEventType(e['type']);
        if (type != 'goal') continue;
        final assist = _assistName(e);
        if (assist == null) continue;
        if (isRecapStaffSubject(assist, lineups: lineups, squad: squad)) {
          continue;
        }
        _bump(
          assistsAcc,
          assist,
          1,
          photoUrl: resolveRecapPlayerPhoto(assist, squad: squad),
        );
      }

      final score = MatchStatsSchema.resolveMatchScores(doc.data, events: events);
      final hasAnything = score.isKnown ||
          doc.hdmName.isNotEmpty ||
          sedanScorers.isNotEmpty ||
          doc.rating != null;
      // Pas de carte inventée : uniquement score / HDM / buteurs / note stockés.
      if (!hasAnything) continue;
      matchRecaps.add(
        MatchRecapRow(
          matchId: doc.id,
          date: m.date,
          team1: m.team1,
          team2: m.team2,
          logo1: m.logo1,
          logo2: m.logo2,
          competition: m.competition,
          scoreHome: score.isKnown ? score.home : m.score1,
          scoreAway: score.isKnown ? score.away : m.score2,
          hdmName: doc.hdmName.isEmpty ? null : doc.hdmName,
          hdmPhotoUrl: resolveRecapPlayerPhoto(
            doc.hdmName,
            squad: squad,
            playerId: doc.hdmPlayerId,
            explicitUrl: doc.hdmPlayerPhoto,
          ),
          sedanScorers: sedanScorers,
          note: doc.rating?.$1,
        ),
      );
    }

    return SeasonPalmares(
      seasonLabel: seasonLabel,
      scope: scope,
      averageNote: noteRows.isEmpty ? null : noteSum / noteRows.length,
      ratedMatchCount: noteRows.length,
      hdm: hdm,
      noteHistory: noteRows,
      scorers: _sortedTallies(
        goalsAcc,
        crestUrl: club.crestUrl,
        clubName: club.clubName,
      ),
      assists: _sortedTallies(
        assistsAcc,
        crestUrl: club.crestUrl,
        clubName: club.clubName,
      ),
      yellowCards: _sortedTallies(
        yellowAcc,
        crestUrl: club.crestUrl,
        clubName: club.clubName,
      ),
      redCards: _sortedTallies(
        redAcc,
        crestUrl: club.crestUrl,
        clubName: club.clubName,
      ),
      matchRecaps: matchRecaps,
    );
  }

  /// Un match entre dans le récap du [scope] donné (jamais deux scopes à la fois).
  static bool matchesRecapScope(
    MatchModel match,
    SeasonRecapScope scope, {
    bool fromR2 = false,
  }) {
    final r2 = fromR2 ||
        MatchCompetition.isReserveOrR2(match.competition, matchId: match.id);
    final cup = MatchCompetition.isCup(match.competition);

    switch (scope) {
      case SeasonRecapScope.r1:
        if (r2 || cup) return false;
        return MatchCompetition.matchesStatsFilter(
          match.competition,
          categoryId: 'championship',
          championshipLevel: 'Régional 1',
        );
      case SeasonRecapScope.r2:
        if (cup) return false;
        return r2;
      case SeasonRecapScope.cups:
        return cup;
    }
  }

  static String fixtureLabelFor(MatchModel match) {
    final opp = MatchCalendarFilter.involvesSedan(match)
        ? (isSedanName(match.team1) ? match.team2 : match.team1)
        : '${match.team1} — ${match.team2}';
    final trimmed = opp.trim();
    return trimmed.isEmpty ? 'Match' : trimmed;
  }

  static bool isSedanName(String team) {
    final upper = team.toUpperCase();
    return upper.contains('SEDAN') || upper.contains('CSSA');
  }

  static String formatClubNote(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(1).replaceAll('.', ',');
  }

  /// Typos fréquents (OCR / saisie) trop loin pour Levenshtein ≤ 2.
  /// Canonical = orthographe cible ; appliqué aux jetons de [_hdmKey].
  static const Map<String, String> _playerTokenAliases = {
    'nbadogot': 'ngabakoto',
  };

  static String _canonicalPlayerToken(String token) =>
      _playerTokenAliases[token] ?? token;

  /// Clé d’agrégation : ignore n° de maillot et l’ordre des mots.
  /// « 28 Julien Masson » et « Masson Julien » → même clé de base.
  static String _hdmKey(String name) {
    final norm = normalizePlayerName(name);
    if (norm.isEmpty) return '';
    final parts = norm
        .split(' ')
        .where((e) => e.isNotEmpty)
        .map(_canonicalPlayerToken)
        .toList()
      ..sort();
    return parts.join(' ');
  }

  static Set<String> _playerTokens(String key) =>
      key.split(' ').where((e) => e.isNotEmpty).toSet();

  /// Exact, sous-ensemble de jetons, ou appariement souple (initiale / flou).
  static bool _playerKeysCompatible(String a, String b) {
    if (a.isEmpty || b.isEmpty) return false;
    if (a == b) return true;
    final ta = _playerTokens(a);
    final tb = _playerTokens(b);
    if (ta.isEmpty || tb.isEmpty) return false;
    if (ta.length <= tb.length) {
      if (ta.every(tb.contains)) return true;
      return _softTokenCover(ta, tb);
    }
    if (tb.every(ta.contains)) return true;
    return _softTokenCover(tb, ta);
  }

  /// Chaque jeton du plus petit ensemble s’apparie à un jeton distinct du plus grand.
  static bool _softTokenCover(Set<String> needles, Set<String> haystack) {
    final remaining = haystack.toList();
    for (final needle in needles) {
      final idx = remaining.indexWhere((h) => _playerTokensMatch(needle, h));
      if (idx < 0) return false;
      remaining.removeAt(idx);
    }
    return true;
  }

  /// Exact, alias, Levenshtein (noms ≥ 3), ou initiale (1 lettre ↔ prénom).
  static bool _playerTokensMatch(String a, String b) {
    if (a == b) return true;
    final ca = _canonicalPlayerToken(a);
    final cb = _canonicalPlayerToken(b);
    if (ca == cb) return true;
    if (lastNamesResemble(ca, cb)) return true;
    if (a.length == 1 && b.startsWith(a)) return true;
    if (b.length == 1 && a.startsWith(b)) return true;
    return false;
  }

  /// Exact, sinon l’unique bucket compatible (sinon nouvelle ligne).
  static String _resolvePlayerBucket<T>(Map<String, T> map, String key) {
    if (map.containsKey(key)) return key;
    final hits = <String>[
      for (final k in map.keys)
        if (_playerKeysCompatible(key, k)) k,
    ];
    if (hits.length == 1) return hits.first;
    return key;
  }

  static String _richerPlayerKey(String a, String b) {
    final na = _playerTokens(a);
    final nb = _playerTokens(b);
    if (nb.length != na.length) {
      return nb.length > na.length ? b : a;
    }
    final la = na.fold<int>(0, (s, p) => s + p.length);
    final lb = nb.fold<int>(0, (s, p) => s + p.length);
    if (lb > la) return b;
    return a;
  }

  static void _rekeyPlayerBucket<T>(
    Map<String, T> map,
    String currentKey,
    String incomingKey,
    T acc,
  ) {
    final richer = _richerPlayerKey(currentKey, incomingKey);
    if (richer == currentKey) return;
    map.remove(currentKey);
    map[richer] = acc;
  }

  /// Préfère n° de maillot, sinon le libellé le plus complet (prénom > initiale).
  static String _preferredPlayerLabel(String current, String candidate) {
    final a = current.trim();
    final b = candidate.trim();
    if (b.isEmpty) return a;
    if (a.isEmpty) return b;
    final aNum = _hasLeadingJerseyNumber(a);
    final bNum = _hasLeadingJerseyNumber(b);
    if (bNum && !aNum) return b;
    if (aNum && !bNum) return a;
    final aScore = _labelCompleteness(a);
    final bScore = _labelCompleteness(b);
    if (bScore > aScore) return b;
    return a;
  }

  /// Plus de jetons, puis longueur totale (Yeni > Y, Douada > D).
  static int _labelCompleteness(String name) {
    final parts = _playerTokens(_hdmKey(name));
    final charLen = parts.fold<int>(0, (sum, p) => sum + p.length);
    return parts.length * 1000 + charLen;
  }

  static bool _hasLeadingJerseyNumber(String name) =>
      RegExp(r'^\d+\s*[-.]?\s*\S').hasMatch(name.trim());

  static String? _assistName(Map<String, dynamic> e) {
    for (final key in const [
      'assist',
      'assistPlayer',
      'assister',
      'passeur',
      'assistName',
    ]) {
      final raw = (e[key] ?? '').toString().trim();
      if (raw.isNotEmpty && raw != '?' && raw.toLowerCase() != 'inconnu') {
        return raw;
      }
    }
    return null;
  }

  static void _bump(
    Map<String, _StatAcc> map,
    String name,
    int n, {
    String? photoUrl,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final key = _hdmKey(trimmed);
    if (key.isEmpty) return;
    final bucket = _resolvePlayerBucket(map, key);
    final acc = map[bucket];
    if (acc == null) {
      map[bucket] = _StatAcc(displayName: trimmed, count: n, photoUrl: photoUrl);
    } else {
      acc.count += n;
      acc.displayName = _preferredPlayerLabel(acc.displayName, trimmed);
      if ((acc.photoUrl == null || acc.photoUrl!.isEmpty) &&
          photoUrl != null &&
          photoUrl.isNotEmpty) {
        acc.photoUrl = photoUrl;
      }
      _rekeyPlayerBucket(map, bucket, key, acc);
    }
  }

  static List<PlayerStatTally> _sortedTallies(
    Map<String, _StatAcc> map, {
    String? crestUrl,
    String? clubName,
  }) {
    final list = map.values
        .map(
          (a) => PlayerStatTally(
            name: a.displayName,
            count: a.count,
            photoUrl: a.photoUrl,
            crestUrl: crestUrl,
            clubName: clubName,
          ),
        )
        .toList()
      ..sort((a, b) {
        if (a.count != b.count) return b.count.compareTo(a.count);
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return list;
  }

  /// Portrait stocké uniquement. Jamais le blason (`motmVoteWinnerLogo`).
  static String? resolveRecapPlayerPhoto(
    String name, {
    SedanSquad? squad,
    String? playerId,
    String? explicitUrl,
  }) {
    final explicit = _httpUrl(explicitUrl);
    if (explicit != null) return explicit;
    if (squad == null || squad.isEmpty) return null;
    final hit = squad.matchVoteLabel(
      name,
      sedanSide: true,
      playerId: playerId,
    );
    return _httpUrl(hit?.photoUrl);
  }

  /// Coach / staff : champ d’événement, libellé, coach de la compo, ou poste effectif.
  static bool isRecapStaffSubject(
    String name, {
    Map<String, dynamic>? event,
    MatchLineups? lineups,
    SedanSquad? squad,
    String? playerId,
  }) {
    if (event != null && _eventMarksStaff(event)) return true;
    final trimmed = name.trim();
    if (trimmed.isEmpty) return false;
    if (MatchLineupSide.isStaffOrCoachLabel(trimmed)) return true;
    if (lineups != null) {
      for (final coach in [lineups.home.coach, lineups.away.coach]) {
        if (_samePerson(trimmed, coach)) return true;
      }
    }
    if (squad != null && !squad.isEmpty) {
      final hit = squad.matchVoteLabel(
        trimmed,
        sedanSide: true,
        playerId: playerId,
      );
      if (hit != null && _positionIsStaff(hit.position)) return true;
    }
    return false;
  }

  static bool _eventCountsForBoards(
    Map<String, dynamic> event,
    MatchLineups lineups,
    SedanSquad squad,
  ) {
    if (_eventMarksStaff(event)) return false;
    final player = (event['player'] ?? '').toString();
    if (player.trim().isEmpty) return true;
    return !isRecapStaffSubject(
      player,
      lineups: lineups,
      squad: squad,
      playerId: _eventPlayerId(event),
    );
  }

  static bool _eventMarksStaff(Map<String, dynamic> event) {
    if (event['isCoach'] == true || event['isStaff'] == true) return true;
    if (event['staff'] == true) return true;
    for (final key in const [
      'role',
      'playerRole',
      'position',
      'fonction',
      'personType',
      'subject',
      'actorRole',
    ]) {
      final raw = (event[key] ?? '').toString().trim();
      if (raw.isEmpty) continue;
      if (MatchLineupSide.isStaffOrCoachLabel(raw)) return true;
      if (_positionIsStaff(raw)) return true;
    }
    return false;
  }

  static bool _positionIsStaff(String? position) {
    final raw = (position ?? '').trim();
    if (raw.isEmpty) return false;
    final upper = raw.toUpperCase();
    if (const {'GB', 'DEF', 'MIL', 'ATT'}.contains(upper)) return false;
    if (MatchLineupSide.isStaffOrCoachLabel(raw)) return true;
    return const {
      'COACH',
      'ENT',
      'STAFF',
      'DT',
      'PREP',
      'KINE',
      'ADJ',
      'ADJOINT',
      'ENTRAINEUR',
      'COACHING',
    }.contains(upper);
  }

  static bool _samePerson(String a, String b) {
    final na = normalizePlayerName(a);
    final nb = normalizePlayerName(b);
    return na.isNotEmpty && na == nb;
  }

  static String? _eventPlayerId(Map<String, dynamic> event) {
    for (final key in const ['playerId', 'squadPlayerId', 'sedanPlayerId']) {
      final id = (event[key] ?? '').toString().trim();
      if (id.isNotEmpty) return id;
    }
    return null;
  }

  static String? _playerIdOnEvents(
    List<Map<String, dynamic>> events,
    String name,
  ) {
    for (final e in events) {
      if ((e['player'] ?? '').toString().trim() != name.trim()) continue;
      final id = _eventPlayerId(e);
      if (id != null) return id;
    }
    return null;
  }

  static String? _photoOnEvents(
    List<Map<String, dynamic>> events,
    String name,
  ) {
    for (final e in events) {
      if ((e['player'] ?? '').toString().trim() != name.trim()) continue;
      for (final key in const ['photoUrl', 'playerPhoto', 'photo']) {
        final url = _httpUrl((e[key] ?? '').toString());
        if (url != null) return url;
      }
    }
    return null;
  }

  static String? _httpUrl(String? raw) {
    final u = (raw ?? '').trim();
    if (u.startsWith('https://') || u.startsWith('http://')) return u;
    return null;
  }

  static ({String? crestUrl, String clubName}) _sedanClubMark(
    List<SeasonPalmaresMatchDoc> docs,
  ) {
    var clubName = 'CS Sedan Ardennes';
    String? crestUrl;
    for (final doc in docs) {
      final m = doc.match;
      if (m == null) continue;
      if (isSedanName(m.team1)) {
        if (m.team1.trim().isNotEmpty) clubName = m.team1.trim();
        final logo = (m.logo1 ?? '').trim();
        if (crestUrl == null && logo.isNotEmpty) crestUrl = logo;
      } else if (isSedanName(m.team2)) {
        if (m.team2.trim().isNotEmpty) clubName = m.team2.trim();
        final logo = (m.logo2 ?? '').trim();
        if (crestUrl == null && logo.isNotEmpty) crestUrl = logo;
      }
    }
    return (crestUrl: crestUrl, clubName: clubName);
  }

  static ({String? crestUrl, String clubName}) _clubMarkForHdm(
    SeasonPalmaresMatchDoc doc, {
    required ({String? crestUrl, String clubName}) fallback,
  }) {
    final team = (doc.data['motmVoteWinnerTeamName'] ?? '').toString().trim();
    final m = doc.match;
    if (team.isNotEmpty && !isSedanName(team) && m != null) {
      final t1 = m.team1.trim();
      final t2 = m.team2.trim();
      if (t1.toUpperCase() == team.toUpperCase()) {
        final logo = (m.logo1 ?? '').trim();
        return (crestUrl: logo.isEmpty ? null : logo, clubName: t1);
      }
      if (t2.toUpperCase() == team.toUpperCase()) {
        final logo = (m.logo2 ?? '').trim();
        return (crestUrl: logo.isEmpty ? null : logo, clubName: t2);
      }
      return (crestUrl: null, clubName: team);
    }
    return fallback;
  }
}

class SeasonPalmaresMatchDoc {
  const SeasonPalmaresMatchDoc({
    required this.id,
    required this.data,
    this.match,
    this.fromR2 = false,
  });

  final String id;
  final Map<String, dynamic> data;
  final MatchModel? match;

  /// Document issu de `matches_r2` (jamais mélangé au R1).
  final bool fromR2;

  SeasonPalmaresMatchDoc copyWith({MatchModel? match}) {
    return SeasonPalmaresMatchDoc(
      id: id,
      data: data,
      match: match ?? this.match,
      fromR2: fromR2,
    );
  }

  String get hdmName {
    if (data['showMotm'] == false) return '';
    final published = (data['manOfTheMatchName'] as String? ?? '').trim();
    if (published.isNotEmpty) return published;
    return (data['motmVoteWinnerName'] as String? ?? '').trim();
  }

  /// Id effectif du HDM s’il est stocké (pas l’id de candidat du vote).
  String? get hdmPlayerId {
    for (final key in const [
      'manOfTheMatchPlayerId',
      'motmVoteWinnerPlayerId',
      'hdmPlayerId',
    ]) {
      final id = (data[key] ?? '').toString().trim();
      if (id.isNotEmpty) return id;
    }
    final winnerId = (data['motmVoteWinnerId'] ?? '').toString().trim();
    final raw = data['motmVoteCandidates'];
    if (winnerId.isEmpty || raw is! List) return null;
    for (final item in raw) {
      if (item is! Map) continue;
      if ((item['id'] ?? '').toString().trim() != winnerId) continue;
      final pid = (item['playerId'] ?? '').toString().trim();
      if (pid.isNotEmpty) return pid;
    }
    return null;
  }

  /// Photo joueur explicite. Le blason `motmVoteWinnerLogo` n’est pas un portrait.
  String? get hdmPlayerPhoto {
    for (final key in const [
      'manOfTheMatchPhotoUrl',
      'hdmPhotoUrl',
      'motmVoteWinnerPhoto',
    ]) {
      final url = SeasonPalmares._httpUrl((data[key] ?? '').toString());
      if (url != null) return url;
    }
    final winnerId = (data['motmVoteWinnerId'] ?? '').toString().trim();
    final raw = data['motmVoteCandidates'];
    if (winnerId.isEmpty || raw is! List) return null;
    for (final item in raw) {
      if (item is! Map) continue;
      if ((item['id'] ?? '').toString().trim() != winnerId) continue;
      for (final key in const ['photoUrl', 'photo']) {
        final url = SeasonPalmares._httpUrl((item[key] ?? '').toString());
        if (url != null) return url;
      }
    }
    return null;
  }

  /// (moyenne, total votes) si une vraie note est persistée sur le match.
  (double, int)? get rating {
    final totalRaw = data['matchRatingTotal'];
    final total = totalRaw is num ? totalRaw.toInt() : 0;
    if (total <= 0) return null;
    final avgRaw = data['matchRatingAverage'];
    final sumRaw = data['matchRatingSum'];
    var avg = avgRaw is num ? avgRaw.toDouble() : 0.0;
    final sum = sumRaw is num ? sumRaw.toInt() : 0;
    if (avg <= 0 && sum > 0) avg = sum / total;
    if (avg <= 0) return null;
    return (avg, total);
  }

  MatchModel? toMatchModel() {
    final date = _dateOf(data['date']);
    if (date == null) return null;
    MatchStatus status;
    switch (data['status']) {
      case 'live':
        status = MatchStatus.live;
        break;
      case 'finished':
        status = MatchStatus.finished;
        break;
      default:
        status = MatchStatus.upcoming;
    }
    final resolved = MatchStatsSchema.resolveMatchScores(data);
    return MatchModel(
      id: id,
      team1: (data['team1'] as String? ?? '').trim(),
      team2: (data['team2'] as String? ?? '').trim(),
      logo1: (data['logo1'] as String?)?.trim(),
      logo2: (data['logo2'] as String?)?.trim(),
      score1: resolved.isKnown
          ? resolved.home
          : MatchModel.parseScoreField(data['score1']),
      score2: resolved.isKnown
          ? resolved.away
          : MatchModel.parseScoreField(data['score2']),
      date: date,
      competition: (data['competition'] as String? ?? 'Championnat').trim(),
      status: status,
      fffSeason: data['fffSeason']?.toString(),
      manual: data['manual'] == true,
    );
  }

  static DateTime? _dateOf(Object? value) {
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    return null;
  }
}

class HdmPlayerTally {
  const HdmPlayerTally({
    required this.name,
    required this.count,
    required this.matches,
    this.photoUrl,
    this.crestUrl,
    this.clubName,
  });

  final String name;
  final int count;
  final List<HdmMatchRef> matches;
  final String? photoUrl;
  final String? crestUrl;
  final String? clubName;
}

class HdmMatchRef {
  const HdmMatchRef({
    required this.matchId,
    required this.date,
    required this.fixtureLabel,
  });

  final String matchId;
  final DateTime date;
  final String fixtureLabel;
}

class RatedMatchRow {
  const RatedMatchRow({
    required this.matchId,
    required this.date,
    required this.fixtureLabel,
    required this.average,
    required this.totalVotes,
  });

  final String matchId;
  final DateTime date;
  final String fixtureLabel;
  final double average;
  final int totalVotes;
}

class PlayerStatTally {
  const PlayerStatTally({
    required this.name,
    required this.count,
    this.photoUrl,
    this.crestUrl,
    this.clubName,
  });

  final String name;
  final int count;
  final String? photoUrl;
  final String? crestUrl;
  final String? clubName;
}

class MatchRecapRow {
  const MatchRecapRow({
    required this.matchId,
    required this.date,
    required this.team1,
    required this.team2,
    required this.competition,
    this.logo1,
    this.logo2,
    this.scoreHome,
    this.scoreAway,
    this.hdmName,
    this.hdmPhotoUrl,
    this.sedanScorers = const [],
    this.note,
  });

  final String matchId;
  final DateTime date;
  final String team1;
  final String team2;
  final String? logo1;
  final String? logo2;
  final String competition;
  final int? scoreHome;
  final int? scoreAway;
  final String? hdmName;
  final String? hdmPhotoUrl;
  final List<String> sedanScorers;
  final double? note;

  bool get hasScore => scoreHome != null && scoreAway != null;
}

class _HdmAcc {
  _HdmAcc({
    required this.displayName,
    required this.matches,
    this.photoUrl,
    this.crestUrl,
    this.clubName,
  });

  String displayName;
  final List<HdmMatchRef> matches;
  String? photoUrl;
  String? crestUrl;
  String? clubName;
}

class _StatAcc {
  _StatAcc({required this.displayName, required this.count, this.photoUrl});

  String displayName;
  int count;
  String? photoUrl;
}

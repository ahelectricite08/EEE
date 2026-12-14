import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/fff_season_config.dart';
import '../models/match_model.dart';
import '../utils/match_competition.dart';
import 'season_config_service.dart';

class MatchStatsService {
  static final _db = FirebaseFirestore.instance;

  static final Map<String, (String, DateTime)> _formCache = {};
  static final Map<String, (String?, DateTime)> _rankCache = {};
  static final Map<String, (Map<String, dynamic>?, DateTime)> _statsCache = {};
  /// Forme / rang : pas besoin de retélécharger 120 matchs toutes les 2 min.
  static const _ttl = Duration(minutes: 20);

  static List<QueryDocumentSnapshot<Map<String, dynamic>>>? _finishedDocs;
  static DateTime? _finishedDocsAt;
  static List<Map<String, dynamic>>? _rankingRows;
  static DateTime? _rankingRowsAt;

  /// Cache disque s’il existe (les listeners matchs y écrivent les diffs).
  /// Serveur seulement si le téléphone n’a encore rien.
  static Future<QuerySnapshot<Map<String, dynamic>>> _cacheFirst(
    Query<Map<String, dynamic>> query,
  ) async {
    try {
      final local = await query.get(const GetOptions(source: Source.cache));
      if (local.docs.isNotEmpty) return local;
    } catch (e) {
      debugPrint('[MatchStats] cache: $e');
    }
    return query.get(const GetOptions(source: Source.serverAndCache));
  }

  static void clearCache() {
    _formCache.clear();
    _rankCache.clear();
    _statsCache.clear();
    _finishedDocs = null;
    _finishedDocsAt = null;
    _rankingRows = null;
    _rankingRowsAt = null;
  }

  static Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
      _loadFinishedDocs() async {
    final cached = _finishedDocs;
    final at = _finishedDocsAt;
    if (cached != null &&
        at != null &&
        DateTime.now().difference(at) < _ttl) {
      return cached;
    }
    final query = _db
        .collection('matches')
        .where('status', isEqualTo: 'finished')
        .orderBy('date', descending: true)
        .limit(120);
    final snap = await _cacheFirst(query);
    _finishedDocs = snap.docs;
    _finishedDocsAt = DateTime.now();
    return snap.docs;
  }

  static Future<List<Map<String, dynamic>>> _loadRankingRows() async {
    final cached = _rankingRows;
    final at = _rankingRowsAt;
    if (cached != null &&
        at != null &&
        DateTime.now().difference(at) < _ttl) {
      return cached;
    }
    final snap = await _cacheFirst(_db.collection('ranking'));
    final rows = snap.docs.map((d) => d.data()).toList();
    _rankingRows = rows;
    _rankingRowsAt = DateTime.now();
    return rows;
  }

  /// Derniers résultats (W/D/L) pour [teamName], **uniquement** sur la saison [seasonLabel].
  static Future<String> getForm(
    String teamName, {
    int last = 5,
    DateTime? before,
    required String seasonLabel,
  }) async {
    final cacheKey =
        '${_teamKey(teamName)}|$seasonLabel|${before?.toIso8601String() ?? 'now'}';
    final cached = _formCache[cacheKey];
    if (cached != null && DateTime.now().difference(cached.$2) < _ttl) {
      return cached.$1;
    }

    final finished = await _loadFinishedDocs();

    final cutoff = before ?? DateTime.now();
    final seenMatches = <String>{};
    final docs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    for (final doc in finished) {
      final data = doc.data();
      if (!FffSeasonConfig.matchDocBelongsToSeason(data, seasonLabel)) {
        continue;
      }
      if (!MatchCompetition.isRegularSeason(data['competition']?.toString())) {
        continue;
      }
      final rawDate = data['date'];
      if (rawDate is! Timestamp) continue;
      if (!rawDate.toDate().isBefore(cutoff)) continue;
      final team1 = data['team1']?.toString() ?? '';
      final team2 = data['team2']?.toString() ?? '';
      if (!_sameTeam(teamName, team1) && !_sameTeam(teamName, team2)) {
        continue;
      }

      final signature = _matchSignature(data);
      if (!seenMatches.add(signature)) continue;
      docs.add(doc);
      if (docs.length >= last) break;
    }

    final form = docs
        .map((doc) {
          final d = doc.data();
          final isTeam1 = _sameTeam(teamName, d['team1']?.toString() ?? '');
          final s1 = (d['score1'] as num?)?.toInt() ?? 0;
          final s2 = (d['score2'] as num?)?.toInt() ?? 0;
          final myScore = isTeam1 ? s1 : s2;
          final oppScore = isTeam1 ? s2 : s1;
          if (myScore > oppScore) return 'W';
          if (myScore < oppScore) return 'L';
          return 'D';
        })
        .join('');

    _formCache[cacheKey] = (form, DateTime.now());
    return form;
  }

  static Future<String?> getRank(
    String teamName, {
    String? seasonLabel,
  }) async {
    final key = '${_teamKey(teamName)}|r|${seasonLabel ?? '_'}';
    final cached = _rankCache[key];
    if (cached != null && DateTime.now().difference(cached.$2) < _ttl) {
      return cached.$1;
    }

    final ranking = await _loadRankingRows();

    Map<String, dynamic>? pickRow() {
      if (ranking.isEmpty) return null;
      final rows = ranking
          .where((row) {
            if (seasonLabel == null) return true;
            final s = row['season'] as String?;
            return s == null || s == seasonLabel;
          })
          .toList();
      if (rows.isEmpty) return null;
      for (final row in rows) {
        final team = row['team']?.toString() ?? '';
        if (_sameTeam(teamName, team)) return row;
      }
      return null;
    }

    final row = pickRow();
    if (row == null) {
      _rankCache[key] = (null, DateTime.now());
      return null;
    }
    final pos = row['position']?.toString();
    _rankCache[key] = (pos, DateTime.now());
    return pos;
  }

  static Future<Map<String, dynamic>?> getStats(
    String teamName, {
    String? seasonLabel,
  }) async {
    final key = '${_teamKey(teamName)}|s|${seasonLabel ?? '_'}';
    final cached = _statsCache[key];
    if (cached != null && DateTime.now().difference(cached.$2) < _ttl) {
      return cached.$1;
    }
    final ranking = await _loadRankingRows();

    Map<String, dynamic>? pickRow() {
      if (ranking.isEmpty) return null;
      final rows = ranking
          .where((row) {
            if (seasonLabel == null) return true;
            final s = row['season'] as String?;
            return s == null || s == seasonLabel;
          })
          .toList();
      if (rows.isEmpty) return null;
      for (final row in rows) {
        final team = row['team']?.toString() ?? '';
        if (_sameTeam(teamName, team)) return row;
      }
      return null;
    }

    final data = pickRow();
    if (data == null) {
      _statsCache[key] = (null, DateTime.now());
      return null;
    }
    final stats = <String, dynamic>{
      'v': data['v'],
      'n': data['n'],
      'd': data['d'],
    };
    _statsCache[key] = (stats, DateTime.now());
    return stats;
  }

  static Future<MatchModel> enrich(MatchModel match) async {
    if (!MatchCompetition.isRegularSeason(match.competition)) {
      return MatchModel(
        id: match.id,
        team1: match.team1,
        team2: match.team2,
        logo1: match.logo1,
        logo2: match.logo2,
        score1: match.score1,
        score2: match.score2,
        date: match.date,
        competition: match.competition,
        status: match.status,
        replayVideoId: match.replayVideoId,
        youtubeUrl: match.youtubeUrl,
        stats: match.stats,
        stadiumImageUrl: match.stadiumImageUrl,
        lieu: match.lieu,
        ville: match.ville,
        city: match.city,
        earlyPublish: match.earlyPublish,
        statsState: match.statsState,
        showStats: match.showStats,
        fffSeason: match.fffSeason,
      );
    }

    final cfg = await SeasonConfigService.getCurrent();
    final season = (match.fffSeason != null && match.fffSeason!.trim().isNotEmpty)
        ? match.fffSeason!.trim()
        : cfg.seasonLabel;
    final useLiveRanking = season == cfg.seasonLabel;

    final results = await Future.wait([
      getForm(match.team1, before: match.date, seasonLabel: season),
      getForm(match.team2, before: match.date, seasonLabel: season),
      useLiveRanking
          ? getRank(match.team1, seasonLabel: season)
          : Future.value(match.rank1),
      useLiveRanking
          ? getRank(match.team2, seasonLabel: season)
          : Future.value(match.rank2),
      useLiveRanking
          ? getStats(match.team1, seasonLabel: season)
          : Future.value(null),
      useLiveRanking
          ? getStats(match.team2, seasonLabel: season)
          : Future.value(null),
    ]);

    String? wdl(Map<String, dynamic>? s) {
      if (s == null) return null;
      final v = s['v'];
      final n = s['n'];
      final d = s['d'];
      if (v == null && n == null && d == null) return null;
      return '${v ?? 0}V ${n ?? 0}N ${d ?? 0}D';
    }

    return MatchModel(
      id: match.id,
      team1: match.team1,
      team2: match.team2,
      logo1: match.logo1,
      logo2: match.logo2,
      score1: match.score1,
      score2: match.score2,
      date: match.date,
      competition: match.competition,
      status: match.status,
      replayVideoId: match.replayVideoId,
      youtubeUrl: match.youtubeUrl,
      stats: match.stats,
      form1: results[0] as String,
      form2: results[1] as String,
      rank1: (results[2] as String?) ?? match.rank1,
      rank2: (results[3] as String?) ?? match.rank2,
      wdl1: wdl(results[4] as Map<String, dynamic>?),
      wdl2: wdl(results[5] as Map<String, dynamic>?),
      stadiumImageUrl: match.stadiumImageUrl,
      lieu: match.lieu,
      ville: match.ville,
      city: match.city,
      earlyPublish: match.earlyPublish,
      fffSeason: match.fffSeason,
    );
  }

  static Future<List<MatchModel>> enrichAll(List<MatchModel> matches) async {
    if (matches.isEmpty) return matches;
    try {
      final out = <MatchModel>[];
      const chunk = 3;
      for (var i = 0; i < matches.length; i += chunk) {
        final end = i + chunk > matches.length ? matches.length : i + chunk;
        final slice = matches.sublist(i, end);
        out.addAll(await Future.wait(slice.map(enrich)));
        if (end < matches.length) {
          await Future<void>.delayed(Duration.zero);
        }
      }
      return out;
    } catch (e) {
      debugPrint('[MatchStatsService] enrichAll error: $e');
      return matches;
    }
  }

  static String _teamKey(String value) {
    final normalized = value
        .toUpperCase()
        .replaceAll(RegExp(r'[ÉÈÊË]'), 'E')
        .replaceAll(RegExp(r'[ÀÂÄ]'), 'A')
        .replaceAll(RegExp(r'[ÎÏ]'), 'I')
        .replaceAll(RegExp(r'[ÔÖ]'), 'O')
        .replaceAll(RegExp(r'[ÛÜÙ]'), 'U')
        .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ')
        .trim();
    if (normalized.contains('SEDAN') || normalized.contains('CSSA')) {
      return 'SEDAN';
    }
    return normalized;
  }

  static bool _sameTeam(String a, String b) {
    final left = _teamKey(a);
    final right = _teamKey(b);
    if (left.isEmpty || right.isEmpty) return false;
    if (left == right) return true;
    if (left.contains(right) || right.contains(left)) return true;
    final leftWords = left.split(' ').where((w) => w.length > 3).toSet();
    final rightWords = right.split(' ').where((w) => w.length > 3).toSet();
    return leftWords.intersection(rightWords).isNotEmpty;
  }

  static String _matchSignature(Map<String, dynamic> data) {
    final date = data['date'] is Timestamp
        ? (data['date'] as Timestamp).toDate().toIso8601String()
        : '';
    final teams = <String>[
      _teamKey(data['team1']?.toString() ?? ''),
      _teamKey(data['team2']?.toString() ?? ''),
    ]..sort();
    return [
      date,
      teams.join('|'),
      (data['score1'] as num?)?.toInt() ?? 0,
      (data['score2'] as num?)?.toInt() ?? 0,
    ].join('|');
  }
}

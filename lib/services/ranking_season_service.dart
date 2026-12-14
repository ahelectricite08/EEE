import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fff_season_config.dart';
import 'season_config_service.dart';

/// Compétition classement (R1 club / R2 réserve).
enum RankingCompetition { r1, r2 }

/// Ligne classement FFF (données brutes, jamais recalculées).
class RankingSeasonRow {
  final int position;
  final String team;
  final String? logo;
  final int mj;
  final int v;
  final int n;
  final int d;
  final int bf;
  final int bc;
  final int pts;
  final int journee;
  final String? forme;
  final DateTime? updatedAt;

  const RankingSeasonRow({
    required this.position,
    required this.team,
    this.logo,
    this.mj = 0,
    this.v = 0,
    this.n = 0,
    this.d = 0,
    this.bf = 0,
    this.bc = 0,
    this.pts = 0,
    this.journee = 0,
    this.forme,
    this.updatedAt,
  });

  factory RankingSeasonRow.fromMap(
    Map<String, dynamic> m, {
    DateTime? fallbackUpdatedAt,
  }) {
    int i(dynamic v) => (v is num) ? v.toInt() : int.tryParse('$v') ?? 0;
    DateTime? ts(dynamic v) {
      if (v is Timestamp) return v.toDate();
      return null;
    }

    return RankingSeasonRow(
      position: i(m['position']),
      team: (m['team'] as String?)?.trim() ?? '',
      logo: (m['logo'] as String?)?.trim(),
      mj: i(m['mj']),
      v: i(m['v']),
      n: i(m['n']),
      d: i(m['d']),
      bf: i(m['bf']),
      bc: i(m['bc']),
      pts: i(m['pts']),
      journee: i(m['journee']),
      forme: (m['forme'] as String?)?.trim(),
      updatedAt: ts(m['updatedAt']) ?? fallbackUpdatedAt,
    );
  }
}

/// Tableau d’une saison / compétition.
class RankingSeasonTable {
  final RankingCompetition competition;
  final String seasonLabel;
  final String leagueLabel;
  final int journee;
  final List<RankingSeasonRow> rows;
  final bool isLive;
  final DateTime? updatedAt;

  const RankingSeasonTable({
    required this.competition,
    required this.seasonLabel,
    required this.leagueLabel,
    required this.rows,
    this.journee = 0,
    this.isLive = false,
    this.updatedAt,
  });
}

/// API data classement année par année (R1 / R2).
///
/// - Saison courante → collections live `ranking` / `ranking_r2`
/// - Saisons passées → `ranking_archive/{seasonLabel}` (`rows` / `rowsR2`)
///
/// Ne touche pas aux widgets UI (picker saison = autre agent).
class RankingSeasonService {
  RankingSeasonService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  static const archiveCollection = 'ranking_archive';

  /// Saisons disponibles pour [competition], triées (plus récente d’abord).
  /// Inclut toujours la saison live (`app_config/fff_season`) + archives.
  Future<List<String>> listSeasons(RankingCompetition competition) async {
    final cfg = await SeasonConfigService.getCurrent();
    final live = cfg.seasonLabel.trim();
    final arch = await _db.collection(archiveCollection).get();
    final out = <String>{if (live.isNotEmpty) live};
    for (final doc in arch.docs) {
      final d = doc.data();
      final has = competition == RankingCompetition.r1
          ? (d['rows'] is List && (d['rows'] as List).isNotEmpty)
          : (d['rowsR2'] is List && (d['rowsR2'] as List).isNotEmpty);
      if (has) out.add(doc.id);
    }
    final list = out.toList()
      ..sort((a, b) => _seasonSortKey(b).compareTo(_seasonSortKey(a)));
    return list;
  }

  Stream<List<String>> watchSeasons(RankingCompetition competition) async* {
    yield await listSeasons(competition);
    await for (final _ in _db.collection(archiveCollection).snapshots()) {
      yield await listSeasons(competition);
    }
  }

  /// Classement pour [season] (null / vide = saison courante).
  Future<RankingSeasonTable> fetchRanking({
    required RankingCompetition competition,
    String? season,
  }) async {
    final cfg = await SeasonConfigService.getCurrent();
    final live = cfg.seasonLabel.trim();
    final wanted = (season == null || season.trim().isEmpty)
        ? live
        : season.trim();
    if (wanted == live || wanted.isEmpty) {
      return _fetchLive(competition, cfg);
    }
    return _fetchArchive(competition, wanted, cfg);
  }

  Stream<RankingSeasonTable> watchRanking({
    required RankingCompetition competition,
    String? season,
  }) async* {
    yield await fetchRanking(competition: competition, season: season);
    final cfg = await SeasonConfigService.getCurrent();
    final live = cfg.seasonLabel.trim();
    final wanted = (season == null || season.trim().isEmpty)
        ? live
        : season.trim();
    if (wanted == live || wanted.isEmpty) {
      final col = competition == RankingCompetition.r2 ? 'ranking_r2' : 'ranking';
      await for (final _ in _db.collection(col).snapshots()) {
        yield await _fetchLive(
          competition,
          await SeasonConfigService.getCurrent(),
        );
      }
    } else {
      await for (final _
          in _db.collection(archiveCollection).doc(wanted).snapshots()) {
        yield await _fetchArchive(
          competition,
          wanted,
          await SeasonConfigService.getCurrent(),
        );
      }
    }
  }

  Future<RankingSeasonTable> _fetchLive(
    RankingCompetition competition,
    FffSeasonConfig cfg,
  ) async {
    final col = competition == RankingCompetition.r2 ? 'ranking_r2' : 'ranking';
    final snap = await _db.collection(col).get();
    final season = cfg.seasonLabel.trim();
    final docs = snap.docs.where((d) {
      final s = (d.data()['season'] as String?)?.trim();
      return s == null || s.isEmpty || s == season;
    }).toList();
    final use = (docs.length < 8 && snap.docs.length > docs.length)
        ? snap.docs
        : docs;
    use.sort((a, b) {
      final ap = (a.data()['position'] as num?)?.toInt() ?? 999;
      final bp = (b.data()['position'] as num?)?.toInt() ?? 999;
      return ap.compareTo(bp);
    });
    final rows = use
        .map((d) => RankingSeasonRow.fromMap(d.data()))
        .where((r) => r.team.isNotEmpty)
        .toList();
    final journee = rows
        .map((r) => r.journee)
        .fold<int>(0, (a, b) => a > b ? a : b);
    DateTime? updated;
    for (final r in rows) {
      final u = r.updatedAt;
      if (u != null && (updated == null || u.isAfter(updated))) updated = u;
    }
    return RankingSeasonTable(
      competition: competition,
      seasonLabel: season,
      leagueLabel: competition == RankingCompetition.r2
          ? cfg.r2CompetitionDisplayName
          : cfg.competitionDisplayName,
      journee: journee,
      rows: rows,
      isLive: true,
      updatedAt: updated,
    );
  }

  Future<RankingSeasonTable> _fetchArchive(
    RankingCompetition competition,
    String seasonLabel,
    FffSeasonConfig cfg,
  ) async {
    final snap =
        await _db.collection(archiveCollection).doc(seasonLabel).get();
    final d = snap.data() ?? const <String, dynamic>{};
    final raw = competition == RankingCompetition.r2 ? d['rowsR2'] : d['rows'];
    final archiveUpdated = d['updatedAt'] is Timestamp
        ? (d['updatedAt'] as Timestamp).toDate()
        : (d['archivedAt'] is Timestamp
            ? (d['archivedAt'] as Timestamp).toDate()
            : null);
    final rows = <RankingSeasonRow>[];
    if (raw is List) {
      for (final e in raw) {
        if (e is! Map) continue;
        rows.add(RankingSeasonRow.fromMap(
          Map<String, dynamic>.from(e),
          fallbackUpdatedAt: archiveUpdated,
        ));
      }
    }
    rows.sort((a, b) => a.position.compareTo(b.position));
    final league = competition == RankingCompetition.r2
        ? ((d['leagueLabelR2'] as String?)?.trim().isNotEmpty == true
            ? (d['leagueLabelR2'] as String).trim()
            : cfg.r2CompetitionDisplayName)
        : ((d['leagueLabel'] as String?)?.trim().isNotEmpty == true
            ? (d['leagueLabel'] as String).trim()
            : cfg.competitionDisplayName);
    final journee = competition == RankingCompetition.r2
        ? ((d['journeeR2'] as num?)?.toInt() ??
            rows.map((r) => r.journee).fold<int>(0, (a, b) => a > b ? a : b))
        : ((d['journee'] as num?)?.toInt() ??
            rows.map((r) => r.journee).fold<int>(0, (a, b) => a > b ? a : b));
    return RankingSeasonTable(
      competition: competition,
      seasonLabel: seasonLabel,
      leagueLabel: league,
      journee: journee,
      rows: rows,
      isLive: false,
      updatedAt: archiveUpdated,
    );
  }

  static int _seasonSortKey(String label) {
    final m = RegExp(r'^(\d{4})').firstMatch(label.trim());
    return int.tryParse(m?.group(1) ?? '') ?? 0;
  }
}

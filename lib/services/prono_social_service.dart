import 'dart:async';
import 'dart:math';

import 'xp_service.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../features/prono/domain/my_prono.dart';
import '../features/prono/domain/prono_season_rank.dart';
import '../features/prono/presentation/history/recent_prono_row.dart';
import '../models/match_model.dart';
import '../models/private_league.dart';
import '../models/profile_avatars.dart';
import 'league_avatars_service.dart';

class PronoPopularPick {
  final String label;
  final int votes;
  final double share;

  const PronoPopularPick({
    required this.label,
    required this.votes,
    required this.share,
  });
}

/// Résultat de [PronoSocialService.joinLeague] — message prêt pour toast.
class LeagueJoinResult {
  final bool success;
  final String message;
  final bool alreadyMember;

  const LeagueJoinResult({
    required this.success,
    required this.message,
    this.alreadyMember = false,
  });
}

class LeagueStandingEntry {
  final String uid;
  final String displayName;
  final int points;
  final int exactScores;
  final int goodResults;
  final int totalPredictions;
  final int perfectXiCount;
  final int lineupPoints;
  final int firstScorerPoints;
  final String? avatarUrl;

  const LeagueStandingEntry({
    required this.uid,
    required this.displayName,
    required this.points,
    required this.exactScores,
    required this.goodResults,
    required this.totalPredictions,
    this.perfectXiCount = 0,
    this.lineupPoints = 0,
    this.firstScorerPoints = 0,
    this.avatarUrl,
  });
}

/// Ligne classement global (saison) — peloton entier, même ordre pour tous.
class GlobalLeaderboardRow {
  final String uid;
  final String displayName;
  final int points;
  final int exactScores;
  final int perfectXiCount;
  final int lineupPoints;
  final int firstScorerPoints;
  final int rank;
  final String? avatarUrl;

  const GlobalLeaderboardRow({
    required this.uid,
    required this.displayName,
    required this.points,
    required this.exactScores,
    this.perfectXiCount = 0,
    this.lineupPoints = 0,
    this.firstScorerPoints = 0,
    required this.rank,
    this.avatarUrl,
  });

  @override
  bool operator ==(Object other) =>
      other is GlobalLeaderboardRow &&
      uid == other.uid &&
      displayName == other.displayName &&
      points == other.points &&
      exactScores == other.exactScores &&
      perfectXiCount == other.perfectXiCount &&
      lineupPoints == other.lineupPoints &&
      firstScorerPoints == other.firstScorerPoints &&
      rank == other.rank &&
      avatarUrl == other.avatarUrl;

  @override
  int get hashCode => Object.hash(
        uid,
        displayName,
        points,
        exactScores,
        perfectXiCount,
        lineupPoints,
        firstScorerPoints,
        rank,
        avatarUrl,
      );
}

/// Vue classement global : toute la collection, rangs 1…N après le même tri.
class GlobalLeaderboardView {
  final List<GlobalLeaderboardRow> rows;
  final int? myRank;
  final int totalCount;
  final GlobalLeaderboardRow? me;

  const GlobalLeaderboardView({
    required this.rows,
    required this.myRank,
    required this.totalCount,
    required this.me,
  });

  @override
  bool operator ==(Object other) {
    if (other is! GlobalLeaderboardView) return false;
    if (myRank != other.myRank ||
        totalCount != other.totalCount ||
        me != other.me) {
      return false;
    }
    if (rows.length != other.rows.length) return false;
    for (var i = 0; i < rows.length; i++) {
      if (rows[i] != other.rows[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(myRank, totalCount, me, rows.length);
}

/// Rang « Top ligues » (puissance = moyenne des points prono par membre).
///
/// Intentionnellement **sans** `code` : le classement public ne doit pas
/// exposer les codes d’invitation (rejoindre = saisie manuelle / partage).
class TopLeagueRow {
  final String id;
  final String name;
  final List<String> memberIds;
  final int memberCount;
  final int memberPointsSum;
  final double memberPointsAvg;
  final String? avatarId;
  final String? avatarUrl;

  const TopLeagueRow({
    required this.id,
    required this.name,
    required this.memberIds,
    required this.memberCount,
    required this.memberPointsSum,
    required this.memberPointsAvg,
    this.avatarId,
    this.avatarUrl,
  });

  String? get avatarSrc => leagueAvatarSrcFromData({
        if ((avatarId ?? '').trim().isNotEmpty) 'avatarId': avatarId,
        if ((avatarUrl ?? '').trim().isNotEmpty) 'avatarUrl': avatarUrl,
      });

  /// Moyenne affichée (1 décimale si besoin).
  String get memberPointsAvgLabel {
    final rounded = (memberPointsAvg * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) return '${rounded.toInt()}';
    return rounded.toStringAsFixed(1);
  }
}

/// Bilan face-à-face agrégé depuis `prono_duels` (duels terminés).
class DuelRivalStat {
  final String opponentUid;
  final String opponentName;
  final int wins;
  final int losses;
  final int draws;

  const DuelRivalStat({
    required this.opponentUid,
    required this.opponentName,
    required this.wins,
    required this.losses,
    required this.draws,
  });

  int get played => wins + losses + draws;

  /// Points « classement duel » : 3 par victoire, 1 par nul (comme le barème prono).
  int get duelPoints => wins * 3 + draws;
}

class LeagueHistoryPrediction {
  final String uid;
  final String displayName;
  final int score1Pred;
  final int score2Pred;
  final int? points;

  const LeagueHistoryPrediction({
    required this.uid,
    required this.displayName,
    required this.score1Pred,
    required this.score2Pred,
    required this.points,
  });
}

class LeagueHistoryMatch {
  final String matchId;
  final String team1;
  final String team2;
  final DateTime? matchDate;
  final List<LeagueHistoryPrediction> predictions;

  /// Score réel (même source que le prono saison / `matches`) si le match est noté.
  final int? resultScore1;
  final int? resultScore2;

  const LeagueHistoryMatch({
    required this.matchId,
    required this.team1,
    required this.team2,
    required this.matchDate,
    required this.predictions,
    this.resultScore1,
    this.resultScore2,
  });
}

class PronoSocialService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static Future<void> _pushActivity({
    required String type,
    required String title,
    required String subtitle,
    required List<String> memberIds,
    String scope = 'social',
    Map<String, dynamic>? extra,
  }) async {
    try {
      await _db.collection('prono_social_activity').add({
        'type': type,
        'title': title,
        'subtitle': subtitle,
        'memberIds': memberIds,
        'scope': scope,
        'createdAt': FieldValue.serverTimestamp(),
        ...?extra,
      });
    } catch (_) {}
  }

  static const Map<String, String> _defaultLevelLabels = {
    'recruit': 'Recrue',
    'fan': 'Fan',
    'supporter': 'Membre',
    'ultra': 'Ultra',
    'captain': 'Capitaine',
    'legend': 'Legende',
  };
  static const Map<String, int> _defaultXpRules = {
    'leaderboardPoint': 20,
    'predictionSubmitted': 5,
    'exactScoreBonus': 15,
    'goodResultBonus': 8,
    'duelXpUnit': 1,
    'duelWinBonus': 10,
  };
  static const int _defaultLevelStepXp = 120;

  static String currentUidOrEmpty() => _auth.currentUser?.uid ?? '';

  static String resolveDisplayName({
    Map<String, dynamic>? data,
    String? email,
    String fallback = 'Membre',
  }) {
    final firstName = (data?['firstName'] ?? '').toString().trim();
    final lastName = (data?['lastName'] ?? '').toString().trim();
    final displayName = (data?['displayName'] ?? '').toString().trim();
    final name = (data?['name'] ?? '').toString().trim();
    final pronoName =
        ((data?['pronoProfile'] as Map<String, dynamic>?)?['displayName'] ?? '')
            .toString()
            .trim();

    if (firstName.isNotEmpty) {
      return '$firstName${lastName.isNotEmpty ? ' ${lastName[0]}.' : ''}';
    }
    if (displayName.isNotEmpty) return displayName;
    if (name.isNotEmpty) return name;
    if (pronoName.isNotEmpty) return pronoName;
    final safeEmail = (email ?? data?['email'] ?? '').toString().trim();
    if (safeEmail.isNotEmpty) {
      return safeEmail.split('@').first;
    }
    return fallback;
  }

  static int xpFromStats(Map<String, dynamic>? data) {
    return xpFromStatsWithConfig(data);
  }

  /// Même source de vérité pour l’XP : stats classement + duels sur `users.pronoProfile`.
  static Map<String, dynamic> mergeLeaderboardAndPronoProfileForXp(
    Map<String, dynamic>? leaderboardRow,
    Map<String, dynamic>? userDocData,
  ) {
    final lb = Map<String, dynamic>.from(leaderboardRow ?? const {});
    final pp =
        (userDocData?['pronoProfile'] as Map<String, dynamic>?) ?? const {};
    int pick(String key) {
      final a = lb[key];
      if (a is num) return a.toInt();
      final b = pp[key];
      if (b is num) return b.toInt();
      return 0;
    }

    lb['duelXp'] = pick('duelXp');
    lb['duelWins'] = pick('duelWins');
    return lb;
  }

  static Map<String, int> defaultXpRules() =>
      Map<String, int>.from(_defaultXpRules);

  static Map<String, int> xpRules({Map<String, dynamic>? config}) {
    final raw = (config?['xpRules'] as Map<String, dynamic>?) ?? const {};
    return {
      ..._defaultXpRules,
      ...raw.map((key, value) => MapEntry(key, (value as num?)?.toInt() ?? 0)),
    };
  }

  static int levelStepXp({Map<String, dynamic>? config}) {
    return (config?['levelStepXp'] as num?)?.toInt() ?? _defaultLevelStepXp;
  }

  static int xpFromStatsWithConfig(
    Map<String, dynamic>? data, {
    Map<String, dynamic>? config,
  }) {
    final points = (data?['points'] as num?)?.toInt() ?? 0;
    final exact = (data?['exactScores'] as num?)?.toInt() ?? 0;
    final good = (data?['goodResults'] as num?)?.toInt() ?? 0;
    final total = (data?['totalPredictions'] as num?)?.toInt() ?? 0;
    final duelXp = (data?['duelXp'] as num?)?.toInt() ?? 0;
    final duelWins = (data?['duelWins'] as num?)?.toInt() ?? 0;
    final rules = xpRules(config: config);
    return (points * (rules['leaderboardPoint'] ?? 0)) +
        (total * (rules['predictionSubmitted'] ?? 0)) +
        (exact * (rules['exactScoreBonus'] ?? 0)) +
        (good * (rules['goodResultBonus'] ?? 0)) +
        (duelXp * (rules['duelXpUnit'] ?? 0)) +
        (duelWins * (rules['duelWinBonus'] ?? 0));
  }

  /// XP affiché partout : uniquement `users.xp` (système unifié global + prono).
  static int resolvedPronoDisplayXp({
    required Map<String, dynamic> mergedLeaderboardStats,
    Map<String, dynamic>? userDocData,
    Map<String, dynamic>? config,
  }) {
    return XpService.displayXp(userDocData);
  }

  static int levelFromStats(
    Map<String, dynamic>? data, {
    Map<String, dynamic>? config,
  }) {
    final xp = xpFromStatsWithConfig(data, config: config);
    final step = max(1, levelStepXp(config: config));
    return max(1, (xp / step).floor() + 1);
  }

  static String levelTierKey(int level) {
    if (level <= 1) return 'recruit';
    if (level <= 3) return 'fan';
    if (level <= 6) return 'supporter';
    if (level <= 10) return 'ultra';
    if (level <= 15) return 'captain';
    return 'legend';
  }

  static Map<String, String> defaultLevelLabels() =>
      Map<String, String>.from(_defaultLevelLabels);

  static String levelLabel(int level, {Map<String, dynamic>? config}) {
    final labels = {
      ..._defaultLevelLabels,
      ...((config?['levelLabels'] as Map<String, dynamic>?) ?? const {}).map(
        (key, value) => MapEntry(key, value.toString()),
      ),
    };
    return labels[levelTierKey(level)] ?? _defaultLevelLabels['legend']!;
  }

  // ── Système de niveaux dynamiques (app_config/prono_social → levels) ────────

  /// Parse la liste Firestore `levels` (maps parfois typées `_Map<Object?,Object?>`).
  static List<Map<String, dynamic>> levelsListFromFirestore(dynamic raw) {
    if (raw is! List || raw.isEmpty) return [];
    final list = <Map<String, dynamic>>[];
    for (final e in raw) {
      if (e is Map<String, dynamic>) {
        list.add(e);
      } else if (e is Map) {
        list.add(Map<String, dynamic>.from(e));
      }
    }
    list.sort(
      (a, b) => ((a['xpRequired'] as num?) ?? 0).compareTo(
        (b['xpRequired'] as num?) ?? 0,
      ),
    );
    return list;
  }

  /// Retourne la liste triée des niveaux personnalisés, ou vide si non définis.
  static List<Map<String, dynamic>> customLevels(Map<String, dynamic>? config) {
    return levelsListFromFirestore(config?['levels']);
  }

  /// Niveau depuis XP — délègue à [XpService] (`app_settings/xp_levels`).
  static int levelFromXp(int xp, {Map<String, dynamic>? config}) {
    return XpService.levelFromXp(xp, levels: XpService.parseLevels(config));
  }

  static String levelLabelFromXp(int xp, {Map<String, dynamic>? config}) {
    return XpService.levelLabelFromXp(
      xp,
      levels: XpService.parseLevels(config),
    );
  }

  static String? levelImageFromXp(int xp, {Map<String, dynamic>? config}) {
    return XpService.levelImageFromXp(
      xp,
      levels: XpService.parseLevels(config),
    );
  }

  static int? xpToNextLevel(int xp, {Map<String, dynamic>? config}) {
    return XpService.xpToNextLevel(
      xp,
      levels: XpService.parseLevels(config),
    );
  }

  static double progressInLevel(int xp, {Map<String, dynamic>? config}) {
    return XpService.progressInLevel(
      xp,
      levels: XpService.parseLevels(config),
    );
  }

  static double levelProgress(
    Map<String, dynamic>? data, {
    Map<String, dynamic>? config,
  }) {
    final xp = xpFromStatsWithConfig(data, config: config);
    final level = levelFromStats(data, config: config);
    final step = max(1, levelStepXp(config: config));
    final currentFloor = (level - 1) * step;
    return ((xp - currentFloor) / step).clamp(0, 1).toDouble();
  }

  static String levelImageUrl(String levelKey, {Map<String, dynamic>? config}) {
    return ((config?['levelVisuals'] as Map<String, dynamic>?)?[levelKey]
                as Map<String, dynamic>?)?['imageUrl']
            ?.toString() ??
        '';
  }

  static String levelImageUrlForLevel(
    int level, {
    Map<String, dynamic>? config,
  }) {
    return levelImageUrl(levelTierKey(level), config: config);
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> pronoConfigStream() {
    return _db.collection('app_config').doc('prono_social').snapshots();
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> leaderboardEntryStream(
    String uid,
  ) {
    return _db.collection('prono_leaderboard').doc(uid).snapshots();
  }

  /// Classement global. Un seul `snapshots()` (pas un `.get()` à chaque ouverture) :
  /// avec la persistance, le 2e lancement lit le disque puis seulement les docs changés.
  /// Le rang a besoin de toute la collection — on ne la tronque pas.
  /// Branché au premier passage sur Pronos, pas au cold start.
  static Stream<GlobalLeaderboardView> watchGlobalLeaderboardWindow(
    String uid,
  ) {
    return _db.collection('prono_leaderboard').snapshots().map((snap) {
      final ranked =
          rankPronoSeasonEntries<QueryDocumentSnapshot<Map<String, dynamic>>>(
        entries: snap.docs,
        pointsOf: (d) => (d.data()['points'] as num?)?.toInt() ?? 0,
        exactOf: (d) => (d.data()['exactScores'] as num?)?.toInt() ?? 0,
        lineupPointsOf: (d) => (d.data()['lineupPoints'] as num?)?.toInt() ?? 0,
        firstScorerPointsOf: (d) =>
            (d.data()['firstScorerPoints'] as num?)?.toInt() ?? 0,
        uidOf: (d) => d.id,
      );
      final rows = [
        for (final r in ranked) _rowFromDoc(r.entry, r.rank),
      ];
      GlobalLeaderboardRow? me;
      int? myRank;
      for (final row in rows) {
        if (row.uid == uid) {
          me = row;
          myRank = row.rank;
          break;
        }
      }
      return GlobalLeaderboardView(
        rows: rows,
        myRank: myRank,
        totalCount: rows.length,
        me: me,
      );
    }).distinct();
  }

  static GlobalLeaderboardRow _rowFromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    int rank,
  ) {
    final d = doc.data();
    return GlobalLeaderboardRow(
      uid: doc.id,
      displayName: (d['displayName'] ?? 'Membre').toString(),
      points: (d['points'] as num?)?.toInt() ?? 0,
      exactScores: (d['exactScores'] as num?)?.toInt() ?? 0,
      perfectXiCount: (d['perfectXiCount'] as num?)?.toInt() ?? 0,
      lineupPoints: (d['lineupPoints'] as num?)?.toInt() ?? 0,
      firstScorerPoints: (d['firstScorerPoints'] as num?)?.toInt() ?? 0,
      rank: rank,
      avatarUrl: profileAvatarUrlFromData(d),
    );
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> userDocStream(
    String uid,
  ) {
    return _db.collection('users').doc(uid).snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> leaguesForUser(
    String uid,
  ) {
    return _db
        .collection('private_leagues')
        .where('memberIds', arrayContains: uid)
        .orderBy('updatedAt', descending: true)
        .snapshots();
  }

  /// Document brut d’une ligue privée, ou `null` si absente.
  static Future<Map<String, dynamic>?> leagueData(String leagueId) async {
    final snap = await _db.collection('private_leagues').doc(leagueId).get();
    return snap.data();
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> watchLeague(
    String leagueId,
  ) {
    return _db.collection('private_leagues').doc(leagueId).snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> friendRequestsForUser(
    String uid,
  ) {
    return _db
        .collection('friend_requests')
        .where('toUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> sentFriendRequestsForUser(
    String uid,
  ) {
    return _db
        .collection('friend_requests')
        .where('fromUid', isEqualTo: uid)
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> duelsForUser(String uid) {
    return _db
        .collection('prono_duels')
        .where('participantIds', arrayContains: uid)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Stream<DocumentSnapshot<Map<String, dynamic>>> duelStream(
    String duelId,
  ) {
    return _db.collection('prono_duels').doc(duelId).snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> leagueMembersStream(
    String leagueId,
  ) {
    return _db
        .collection('private_leagues')
        .doc(leagueId)
        .collection('events')
        .snapshots();
  }

  static Stream<List<PronoPopularPick>> popularPickStream(String matchId) {
    return _db
        .collection('predictions')
        .where('matchId', isEqualTo: matchId)
        .snapshots()
        .map((snap) {
      if (snap.docs.isEmpty) return const <PronoPopularPick>[];
      final counts = <String, int>{};
      for (final doc in snap.docs) {
        final data = doc.data();
        final label = '${data['score1Pred'] ?? 0}-${data['score2Pred'] ?? 0}';
        counts[label] = (counts[label] ?? 0) + 1;
      }
      final total = snap.docs.length;
      final entries = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      return entries.take(3).map((entry) {
        return PronoPopularPick(
          label: entry.key,
          votes: entry.value,
          share: entry.value / total,
        );
      }).toList();
    });
  }

  static Future<void> syncUserPronoProfile({
    required String uid,
    required String displayName,
  }) async {
    await _db.collection('users').doc(uid).set({
      'displayName': displayName,
      'pronoProfile': {
        'displayName': displayName,
        'updatedAt': FieldValue.serverTimestamp(),
      },
    }, SetOptions(merge: true));
    // Index de recherche ami (collection publique) — indépendant du scoring.
    await ensureSearchablePronoProfile(uid: uid, displayName: displayName);
  }

  /// Upsert `prono_leaderboard/{uid}` pour le classement (identité affichée).
  /// La recherche d’amis passe par `searchUsersForFriends` (collection `users`).
  static Future<void> ensureSearchablePronoProfile({
    required String uid,
    required String displayName,
    String? avatarId,
    String? avatarUrl,
  }) async {
    final name = displayName.trim();
    if (uid.isEmpty || name.isEmpty) return;
    final lower = name.toLowerCase();
    final ref = _db.collection('prono_leaderboard').doc(uid);
    final snap = await ref.get();
    final catalogId = (avatarId ?? '').trim();
    final catalogUrl = (avatarUrl ?? '').trim();
    final avatarPatch = <String, dynamic>{
      if (catalogUrl.isNotEmpty) 'avatarUrl': catalogUrl,
      if (catalogId.isNotEmpty) 'avatarId': catalogId,
    };
    if (catalogUrl.isNotEmpty && catalogId.isNotEmpty) {
      await _db.collection(ProfileAvatar.publicCollection).doc(uid).set({
        'avatarId': catalogId,
        'avatarUrl': catalogUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    if (!snap.exists) {
      await ref.set({
        'uid': uid,
        'displayName': name,
        'displayNameLower': lower,
        'points': 0,
        'exactScores': 0,
        'goodResults': 0,
        'totalPredictions': 0,
        'perfectXiCount': 0,
        'lineupPoints': 0,
        'firstScorerPoints': 0,
        'pronoStreak': 0,
        ...avatarPatch,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return;
    }
    final data = snap.data() ?? const <String, dynamic>{};
    final current = (data['displayName'] ?? '').toString();
    final currentLower = (data['displayNameLower'] ?? '').toString();
    final currentUrl = profileAvatarUrlFromData(data);
    final needName = current != name || currentLower != lower;
    final needAvatar =
        catalogUrl.isNotEmpty && currentUrl != catalogUrl;
    if (!needName && !needAvatar) return;
    await ref.set({
      'uid': uid,
      if (needName) 'displayName': name,
      if (needName) 'displayNameLower': lower,
      ...avatarPatch,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> registerPrediction({
    required String uid,
    required String displayName,
    required bool isNewPrediction,
  }) async {
    await syncUserPronoProfile(uid: uid, displayName: displayName);
    final updates = <String, dynamic>{
      'pronoProfile.lastPredictionAt': FieldValue.serverTimestamp(),
      'pronoProfile.displayName': displayName,
    };
    if (isNewPrediction) {
      updates['pronoProfile.totalPredictionsSubmitted'] = FieldValue.increment(
        1,
      );
    }
    await _db
        .collection('users')
        .doc(uid)
        .set(updates, SetOptions(merge: true));
  }

  /// Clé normalisée pour dédoublonner les noms de ligues (trim + casse).
  static String leagueNameKey(String name) {
    return name.trim().toLowerCase();
  }

  static Future<bool> isLeagueNameTaken(String name) async {
    final key = leagueNameKey(name);
    if (key.isEmpty) return false;
    final snap = await _db
        .collection('private_leagues')
        .where('nameKey', isEqualTo: key)
        .limit(1)
        .get();
    return snap.docs.isNotEmpty;
  }

  /// Crée une ligue. Retourne le code invitation, ou `null` si le nom est déjà pris.
  ///
  /// Initialise `rankingStats` (moyenne points `prono_leaderboard` par membre).
  static Future<String?> createLeague({
    required String ownerUid,
    required String ownerName,
    required String name,
    String? avatarId,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final nameKey = leagueNameKey(trimmed);
    if (await isLeagueNameTaken(trimmed)) {
      return null;
    }
    final emblemFields =
        await LeagueAvatarsService.instance.resolveCreateFields(avatarId);
    final ref = _db.collection('private_leagues').doc();
    final ownerPoints = await _leaderboardPointsForUid(ownerUid);
    await ref.set({
      'id': ref.id,
      'name': trimmed,
      'nameKey': nameKey,
      'ownerUid': ownerUid,
      'ownerName': ownerName,
      'memberIds': [ownerUid],
      'memberNames': [ownerName],
      'memberCount': 1,
      ...emblemFields,
      'rankingStats': {
        'memberPointsSum': ownerPoints,
        'memberPointsAvg': ownerPoints,
        'memberCount': 1,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    // Code via callable Admin SDK (évite le get permission-denied sur un
    // `league_join_codes` encore inexistant). Repli client si CF down.
    var code = '';
    try {
      final res = await FirebaseFunctions.instance
          .httpsCallable('ensurePrivateLeagueInviteCode')
          .call({'leagueId': ref.id});
      final data = Map<String, dynamic>.from(res.data as Map? ?? {});
      code = normalizeLeagueInviteCode((data['code'] ?? '').toString());
    } catch (_) {}
    if (code.isEmpty) {
      code = await ensureInviteCodeMigrated(
        leagueId: ref.id,
        uid: ownerUid,
        league: {
          'ownerUid': ownerUid,
          'memberIds': [ownerUid],
        },
      );
    }
    if (code.isEmpty) {
      await ref.delete();
      return null;
    }
    await _pushActivity(
      type: 'league_created',
      title: '$ownerName a créé une ligue',
      subtitle: trimmed,
      memberIds: [ownerUid],
      extra: {'leagueId': ref.id, 'leagueName': trimmed},
    );
    return code;
  }

  static Future<int> _leaderboardPointsForUid(String uid) async {
    if (uid.isEmpty) return 0;
    try {
      final snap = await _db.collection('prono_leaderboard').doc(uid).get();
      return (snap.data()?['points'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static Future<int> _sumMemberLeaderboardPoints(List<String> memberIds) async {
    var sum = 0;
    for (var i = 0; i < memberIds.length; i += 10) {
      final end = i + 10 > memberIds.length ? memberIds.length : i + 10;
      final chunk = memberIds.sublist(i, end);
      if (chunk.isEmpty) continue;
      final snap = await _db
          .collection('prono_leaderboard')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in snap.docs) {
        sum += (doc.data()['points'] as num?)?.toInt() ?? 0;
      }
    }
    return sum;
  }

  /// Tout membre déjà dans la ligue : lit le code, ou en crée un s’il n’existe
  /// pas (ligues legacy sans `secrets/join`, ex. Team DVCR).
  static Future<String> ensureInviteCodeAvailable({
    required String leagueId,
    required String uid,
    required Map<String, dynamic> league,
  }) async {
    if (leagueId.isEmpty || uid.isEmpty) return '';
    if (!isPrivateLeagueMember(league, uid)) return '';

    try {
      final res = await FirebaseFunctions.instance
          .httpsCallable('ensurePrivateLeagueInviteCode')
          .call({'leagueId': leagueId});
      final data = Map<String, dynamic>.from(res.data as Map? ?? {});
      final code = (data['code'] ?? '').toString().trim().toUpperCase();
      if (code.isNotEmpty) return code;
    } catch (_) {}

    return ensureInviteCodeMigrated(
      leagueId: leagueId,
      uid: uid,
      league: league,
    );
  }

  static Future<String> ensureInviteCodeMigrated({
    required String leagueId,
    required String uid,
    required Map<String, dynamic> league,
  }) async {
    if (leagueId.isEmpty || uid.isEmpty) return '';
    if (!isPrivateLeagueMember(league, uid)) return '';
    final secretRef = _db
        .collection('private_leagues')
        .doc(leagueId)
        .collection('secrets')
        .doc('join');
    String code = '';
    try {
      final secret = await secretRef.get();
      code = (secret.data()?['value'] ?? '').toString().trim().toUpperCase();
    } catch (_) {}
    if (code.isEmpty) {
      code = (league['code'] ?? '').toString().trim().toUpperCase();
    }
    if (code.isEmpty) {
      try {
        final found = await _db
            .collection('league_join_codes')
            .where('leagueId', isEqualTo: leagueId)
            .limit(1)
            .get();
        if (found.docs.isNotEmpty) {
          code = found.docs.first.id.trim().toUpperCase();
        }
      } catch (_) {}
    }
    if (code.isEmpty) {
      for (var attempt = 0; attempt < 8; attempt++) {
        final candidate = _leagueCode();
        try {
          final codeRef = _db.collection('league_join_codes').doc(candidate);
          final existing = await codeRef.get();
          if (existing.exists) continue;
          code = candidate;
          break;
        } catch (_) {
          // get doc absent / non lisible : on tente quand même ce candidat
          code = candidate;
          break;
        }
      }
    }
    if (code.isEmpty) {
      await _healLeagueOwnerUid(leagueId: leagueId, uid: uid, league: league);
      return '';
    }
    final ownerUid = leagueOwnerUidFromData(league);
    try {
      await _db.collection('league_join_codes').doc(code).set({
        'leagueId': leagueId,
        'ownerUid': ownerUid.isNotEmpty ? ownerUid : uid,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
    try {
      await secretRef.set({
        'value': code,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
    try {
      await _db.collection('private_leagues').doc(leagueId).update({
        'code': FieldValue.delete(),
        if (isPrivateLeagueOwner(league, uid)) ..._ownerHealFields(league, uid),
      });
    } catch (_) {
      if (isPrivateLeagueOwner(league, uid)) {
        await _healLeagueOwnerUid(leagueId: leagueId, uid: uid, league: league);
      }
    }
    return code;
  }

  static Map<String, dynamic> _ownerHealFields(
    Map<String, dynamic> league,
    String uid,
  ) {
    return {
      if (leagueOwnerUidNeedsBackfill(league)) 'ownerUid': uid,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  static Future<void> _healLeagueOwnerUid({
    required String leagueId,
    required String uid,
    required Map<String, dynamic> league,
  }) async {
    // Ne vole pas un créateur déjà posé (script admin / owner encore membre).
    if (!leagueOwnerUidNeedsBackfill(league)) return;
    if (!canEditPrivateLeagueEmblem(league, uid) &&
        !isPrivateLeagueOwner(league, uid)) {
      return;
    }
    try {
      await _db
          .collection('private_leagues')
          .doc(leagueId)
          .update(_ownerHealFields(league, uid));
    } catch (_) {}
  }

  /// Salon ouvert : si `ownerUid` manque (ligue old), on le pose sur le
  /// membre qui peut écrire — créé / admin / 1er membre / user courant.
  static Future<void> backfillLeagueOwnerIfMissing({
    required String leagueId,
    required String uid,
    Map<String, dynamic>? league,
  }) async {
    if (leagueId.isEmpty || uid.isEmpty) return;
    final data = league ?? await leagueData(leagueId);
    if (data == null) return;
    await _healLeagueOwnerUid(leagueId: leagueId, uid: uid, league: data);
  }

  /// Code d’invitation : `secrets/join` (membres), sinon doc `league_join_codes`.
  /// Pas de `code` sur le parent — Top ligues ne s’abonne pas à ce stream.
  static Stream<String> watchLeagueInviteCode(String leagueId) {
    if (leagueId.isEmpty) return Stream.value('');

    final secretStream = _db
        .collection('private_leagues')
        .doc(leagueId)
        .collection('secrets')
        .doc('join')
        .snapshots();
    final codesStream = _db
        .collection('league_join_codes')
        .where('leagueId', isEqualTo: leagueId)
        .limit(1)
        .snapshots();

    return Stream<String>.multi((listener) {
      var fromSecret = '';
      var fromCodes = '';

      void emit() {
        final value = pickLeagueInviteCode(
          secret: fromSecret,
          joinCodeId: fromCodes,
        );
        if (!listener.isClosed) listener.add(value);
      }

      final secretSub = secretStream.listen(
        (s) {
          fromSecret = (s.data()?['value'] ?? '').toString().trim();
          emit();
        },
        onError: (_) {
          fromSecret = '';
          emit();
        },
      );
      final codesSub = codesStream.listen(
        (q) {
          fromCodes = q.docs.isEmpty ? '' : q.docs.first.id.trim();
          emit();
        },
        onError: (_) {
          fromCodes = '';
          emit();
        },
      );

      listener
        ..onPause = () {
          secretSub.pause();
          codesSub.pause();
        }
        ..onResume = () {
          secretSub.resume();
          codesSub.resume();
        }
        ..onCancel = () async {
          await secretSub.cancel();
          await codesSub.cancel();
        };
    });
  }

  static Future<void> _deleteJoinCodeArtifacts(String leagueId) async {
    try {
      await _db
          .collection('private_leagues')
          .doc(leagueId)
          .collection('secrets')
          .doc('join')
          .delete();
    } catch (_) {}
    try {
      final codes = await _db
          .collection('league_join_codes')
          .where('leagueId', isEqualTo: leagueId)
          .limit(8)
          .get();
      for (final d in codes.docs) {
        await d.reference.delete();
      }
    } catch (_) {}
  }

  /// Rejoindre une ligue via code salon (callable Admin SDK).
  ///
  /// Retourne un résultat avec message FR clair (succès ou échec métier).
  /// Les erreurs réseau / auth remontent en [FirebaseFunctionsException].
  static Future<LeagueJoinResult> joinLeague({
    required String uid,
    required String displayName,
    required String code,
  }) async {
    if (uid.isEmpty) {
      return const LeagueJoinResult(
        success: false,
        message: 'Connecte-toi pour rejoindre une ligue.',
      );
    }
    final normalized = normalizeLeagueInviteCode(code);
    if (normalized.length < 4 || normalized.length > 12) {
      return const LeagueJoinResult(
        success: false,
        message:
            'Code invalide. Utilise le code à 4–12 caractères (lettres et chiffres), sans espaces.',
      );
    }
    try {
      final res = await FirebaseFunctions.instance
          .httpsCallable('joinPrivateLeagueByCode')
          .call({
        'code': normalized,
        'displayName': displayName,
      });
      final data = Map<String, dynamic>.from(res.data as Map? ?? {});
      if (data['success'] == true) {
        final already = data['alreadyMember'] == true;
        return LeagueJoinResult(
          success: true,
          alreadyMember: already,
          message: already
              ? 'Tu es déjà membre de cette ligue.'
              : 'Ligue rejointe avec succès.',
        );
      }
      return const LeagueJoinResult(
        success: false,
        message: 'Code de ligue introuvable. Vérifie le code avec celui qui t’a invité.',
      );
    } on FirebaseFunctionsException catch (e) {
      final msg = (e.message ?? '').trim();
      if (e.code == 'not-found' || e.code == 'invalid-argument') {
        return LeagueJoinResult(
          success: false,
          message: msg.isNotEmpty
              ? msg
              : 'Code de ligue introuvable. Vérifie le code avec celui qui t’a invité.',
        );
      }
      if (e.code == 'unauthenticated') {
        return const LeagueJoinResult(
          success: false,
          message: 'Connecte-toi pour rejoindre une ligue.',
        );
      }
      rethrow;
    }
  }

  /// Emblème : créateur, admin de ligue, ou membre si owner inexploitable.
  static Future<bool> updateLeagueAvatar({
    required String leagueId,
    required String ownerUid,
    required String avatarId,
  }) async {
    if (leagueId.isEmpty || ownerUid.isEmpty) return false;
    final emblemFields =
        await LeagueAvatarsService.instance.resolveUpdateFields(avatarId);
    if (emblemFields == null) return false;
    final ref = _db.collection('private_leagues').doc(leagueId);
    final snap = await ref.get();
    if (!snap.exists) return false;
    final data = snap.data() ?? const <String, dynamic>{};
    if (!canEditPrivateLeagueEmblem(data, ownerUid)) return false;
    final patch = <String, dynamic>{
      ...emblemFields,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (leagueOwnerUidNeedsBackfill(data)) {
      patch['ownerUid'] = ownerUid;
    }
    await ref.update(patch);
    return true;
  }

  static Future<void> deleteLeague({
    required String leagueId,
    required String ownerUid,
  }) async {
    final ref = _db.collection('private_leagues').doc(leagueId);
    final snap = await ref.get();
    if (!snap.exists) return;
    final data = snap.data() ?? const <String, dynamic>{};
    if (!isPrivateLeagueOwner(data, ownerUid)) return;
    await _deleteJoinCodeArtifacts(leagueId);
    await ref.delete();
  }

  /// Suppression modération (Firestore : `isAdmin()` sur `private_leagues`).
  static Future<void> adminDeleteLeague(String leagueId) async {
    await _deleteJoinCodeArtifacts(leagueId);
    await _db.collection('private_leagues').doc(leagueId).delete();
  }

  /// Tous les duels récents (lecture `isAuth()`), tri par `createdAt`.
  static Stream<QuerySnapshot<Map<String, dynamic>>> allDuelsStream({
    int limit = 200,
  }) {
    return _db
        .collection('prono_duels')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Toutes les ligues récentes, tri par `updatedAt`.
  static Stream<QuerySnapshot<Map<String, dynamic>>> allLeaguesStream({
    int limit = 200,
  }) {
    return _db
        .collection('private_leagues')
        .orderBy('updatedAt', descending: true)
        .limit(limit)
        .snapshots();
  }

  /// Supprime les `duel_picks` puis le document duel (Firestore : admin sur les deux).
  static Future<void> adminDeleteDuel(String duelId) async {
    final picksRef =
        _db.collection('prono_duels').doc(duelId).collection('duel_picks');
    QuerySnapshot<Map<String, dynamic>> snap;
    do {
      snap = await picksRef.limit(400).get();
      if (snap.docs.isEmpty) break;
      var batch = _db.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
    } while (snap.docs.length >= 400);
    await _db.collection('prono_duels').doc(duelId).delete();
  }

  static Future<void> sendFriendRequest({
    required String fromUid,
    required String fromName,
    required String toUid,
    required String toName,
  }) async {
    if (fromUid == toUid) return;
    final existing = await _db
        .collection('friend_requests')
        .where('fromUid', isEqualTo: fromUid)
        .where('toUid', isEqualTo: toUid)
        .where('status', isEqualTo: 'pending')
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) return;

    await _db.collection('friend_requests').add({
      'fromUid': fromUid,
      'fromName': fromName,
      'toUid': toUid,
      'toName': toName,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _pushActivity(
      type: 'friend_request',
      title: '$fromName a envoyé une invitation',
      subtitle: 'Invitation pour $toName',
      memberIds: [fromUid, toUid],
      extra: {'fromUid': fromUid, 'toUid': toUid},
    );
  }

  /// Uid plats, y compris l’ancien format `[[uid]]` écrit par arrayUnion([uid]).
  static List<String> friendIdsFromUser(Map<String, dynamic>? data) {
    final social = data?['social'];
    if (social is! Map) return const [];
    final raw = social['friends'];
    if (raw is! List) return const [];
    final out = <String>[];
    for (final item in raw) {
      if (item is String && item.trim().isNotEmpty) {
        out.add(item.trim());
      } else if (item is List) {
        for (final inner in item) {
          if (inner is String && inner.trim().isNotEmpty) out.add(inner.trim());
        }
      }
    }
    return out.toSet().toList();
  }

  static bool friendListNeedsRepair(Map<String, dynamic>? data) {
    final social = data?['social'];
    if (social is! Map) return false;
    final raw = social['friends'];
    if (raw is! List) return false;
    return raw.any((item) => item is! String);
  }

  static Future<void> repairFriendLists() async {
    await FirebaseFunctions.instance.httpsCallable('repairFriendLists').call();
  }

  static String friendFlowMessage(Object error) {
    if (error is FirebaseFunctionsException) {
      final msg = (error.message ?? '').trim();
      if (msg.isNotEmpty) return msg;
    }
    return 'Impossible pour le moment. Réessaie.';
  }

  static Future<void> acceptFriendRequest({
    required String requestId,
    required String currentUid,
    required String currentName,
    required String otherUid,
    required String otherName,
  }) async {
    await FirebaseFunctions.instance
        .httpsCallable('acceptFriendRequest')
        .call({
      'requestId': requestId,
      'currentName': currentName,
    });
    await _pushActivity(
      type: 'friend_accepted',
      title: '$currentName et $otherName sont maintenant amis',
      subtitle: 'Le réseau DVCR s’agrandit.',
      memberIds: [currentUid, otherUid],
      extra: {'requestId': requestId},
    );
  }

  static Future<void> declineFriendRequest({required String requestId}) async {
    await _db.collection('friend_requests').doc(requestId).set({
      'status': 'declined',
      'declinedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Future<void> removeFriend({
    required String currentUid,
    required String otherUid,
  }) async {
    await FirebaseFunctions.instance.httpsCallable('removeFriend').call({
      'otherUid': otherUid,
    });
  }

  /// Crée un duel et retourne l’id du document (picks séparés : sous-collection `duel_picks`).
  static Future<String> createDuel({
    required String ownerUid,
    required String ownerName,
    required String opponentUid,
    required String opponentName,
    required String matchId,
    required String matchLabel,
  }) async {
    final ref = _db.collection('prono_duels').doc();
    await ref.set({
      'duelLabel': '$ownerName vs $opponentName',
      'ownerUid': ownerUid,
      'ownerName': ownerName,
      'opponentUid': opponentUid,
      'opponentName': opponentName,
      'participantIds': [ownerUid, opponentUid],
      'matchId': matchId,
      'matchLabel': matchLabel,
      'status': 'pending',
      'winnerUid': null,
      'winnerName': null,
      'ownerPoints': null,
      'opponentPoints': null,
      'duelXpReward': 3,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _pushActivity(
      type: 'duel_created',
      title: '$ownerName a lancé un duel',
      subtitle: '$matchLabel contre $opponentName',
      memberIds: [ownerUid, opponentUid],
      extra: {'matchId': matchId, 'duelId': ref.id},
    );
    return ref.id;
  }

  /// Score « fun » réservé au duel (0–99), indépendant du prono championnat.
  static Future<void> saveDuelPick({
    required String duelId,
    required String uid,
    required int score1,
    required int score2,
  }) async {
    final s1 = score1.clamp(0, 99);
    final s2 = score2.clamp(0, 99);
    await _db
        .collection('prono_duels')
        .doc(duelId)
        .collection('duel_picks')
        .doc(uid)
        .set({
      'score1': s1,
      'score2': s2,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  static Stream<Map<String, Map<String, dynamic>>> duelPicksStream(
    String duelId,
  ) {
    return _db
        .collection('prono_duels')
        .doc(duelId)
        .collection('duel_picks')
        .snapshots()
        .map((snap) {
      final out = <String, Map<String, dynamic>>{};
      for (final d in snap.docs) {
        out[d.id] = d.data();
      }
      return out;
    });
  }

  static Future<void> acceptDuel({required String duelId}) async {
    final ref = _db.collection('prono_duels').doc(duelId);
    final snap = await ref.get();
    final data = snap.data() ?? const <String, dynamic>{};
    await ref.update({
      'status': 'in_progress',
      'acceptedAt': FieldValue.serverTimestamp(),
    });
    final ownerUid = (data['ownerUid'] ?? '').toString();
    final opponentUid = (data['opponentUid'] ?? '').toString();
    await _pushActivity(
      type: 'duel_accepted',
      title: 'Duel accepte',
      subtitle: (data['matchLabel'] ?? 'Le duel peut commencer').toString(),
      memberIds: [ownerUid, opponentUid].where((id) => id.isNotEmpty).toList(),
      extra: {'duelId': duelId},
    );
  }

  static Future<void> declineDuel({required String duelId}) async {
    await _db.collection('prono_duels').doc(duelId).update({
      'status': 'declined',
      'declinedAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> cancelDuel({
    required String duelId,
    required String ownerUid,
  }) async {
    final ref = _db.collection('prono_duels').doc(duelId);
    final snap = await ref.get();
    if (!snap.exists) return;
    final data = snap.data()!;
    if ((data['ownerUid'] ?? '') != ownerUid) return;
    await ref.update({
      'status': 'cancelled',
      'cancelledAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<List<LeagueStandingEntry>> leagueLeaderboard(
    List<dynamic> memberIds,
  ) async {
    final ids = memberIds.whereType<String>().toList();
    if (ids.isEmpty) return const [];

    final entries = <LeagueStandingEntry>[];
    final added = <String>{};
    for (var i = 0; i < ids.length; i += 10) {
      final chunk = ids.sublist(i, min(i + 10, ids.length));
      final snap = await _db
          .collection('prono_leaderboard')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in snap.docs) {
        final d = doc.data();
        added.add(doc.id);
        entries.add(
          LeagueStandingEntry(
            uid: doc.id,
            displayName: (d['displayName'] ?? 'Membre').toString(),
            points: (d['points'] as num?)?.toInt() ?? 0,
            exactScores: (d['exactScores'] as num?)?.toInt() ?? 0,
            goodResults: (d['goodResults'] as num?)?.toInt() ?? 0,
            totalPredictions: (d['totalPredictions'] as num?)?.toInt() ?? 0,
            perfectXiCount: (d['perfectXiCount'] as num?)?.toInt() ?? 0,
            lineupPoints: (d['lineupPoints'] as num?)?.toInt() ?? 0,
            firstScorerPoints: (d['firstScorerPoints'] as num?)?.toInt() ?? 0,
            avatarUrl: profileAvatarUrlFromData(d),
          ),
        );
      }
    }
    for (final uid in ids.where((id) => !added.contains(id))) {
      entries.add(
        LeagueStandingEntry(
          uid: uid,
          displayName: 'Membre',
          points: 0,
          exactScores: 0,
          goodResults: 0,
          totalPredictions: 0,
          perfectXiCount: 0,
          lineupPoints: 0,
          firstScorerPoints: 0,
        ),
      );
    }
    entries.sort(
      (a, b) => comparePronoSeasonRank(
        pointsA: a.points,
        exactA: a.exactScores,
        lineupPointsA: a.lineupPoints,
        firstScorerPointsA: a.firstScorerPoints,
        uidA: a.uid,
        pointsB: b.points,
        exactB: b.exactScores,
        lineupPointsB: b.lineupPoints,
        firstScorerPointsB: b.firstScorerPoints,
        uidB: b.uid,
      ),
    );
    return entries;
  }

  static const _scoredPronoPoints = [0, 1, 3];

  static Future<Map<String, String>> _displayNamesFromLeaderboard(
    List<String> ids, {
    Map<String, int>? perfectXiOut,
    Map<String, int>? lineupPointsOut,
    Map<String, int>? firstScorerPointsOut,
    Map<String, String>? avatarUrlOut,
  }) async {
    final names = <String, String>{};
    for (var i = 0; i < ids.length; i += 10) {
      final chunk = ids.sublist(i, min(i + 10, ids.length));
      final snap = await _db
          .collection('prono_leaderboard')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in snap.docs) {
        final d = doc.data();
        names[doc.id] = (d['displayName'] ?? 'Membre').toString();
        if (perfectXiOut != null) {
          perfectXiOut[doc.id] = (d['perfectXiCount'] as num?)?.toInt() ?? 0;
        }
        if (lineupPointsOut != null) {
          lineupPointsOut[doc.id] = (d['lineupPoints'] as num?)?.toInt() ?? 0;
        }
        if (firstScorerPointsOut != null) {
          firstScorerPointsOut[doc.id] =
              (d['firstScorerPoints'] as num?)?.toInt() ?? 0;
        }
        final url = profileAvatarUrlFromData(d);
        if (avatarUrlOut != null && url != null) {
          avatarUrlOut[doc.id] = url;
        }
      }
    }
    return names;
  }

  static Future<QuerySnapshot<Map<String, dynamic>>> _scoredPredictionsForUid(
    String uid,
  ) {
    return _db
        .collection('predictions')
        .where('uid', isEqualTo: uid)
        .where('points', whereIn: _scoredPronoPoints)
        .get();
  }

  static Future<List<LeagueHistoryMatch>> leagueHistory(
    List<dynamic> memberIds, {
    int limit = 8,
  }) async {
    final ids = memberIds.whereType<String>().toList();
    if (ids.isEmpty) return const [];

    final userNames = await _displayNamesFromLeaderboard(ids);

    final grouped = <String, List<LeagueHistoryPrediction>>{};
    final matchMeta = <String, Map<String, dynamic>>{};

    for (final uid in ids) {
      final snap = await _scoredPredictionsForUid(uid);

      for (final doc in snap.docs) {
        final data = doc.data();
        final matchId = (data['matchId'] ?? '').toString();
        if (matchId.isEmpty) continue;

        grouped.putIfAbsent(matchId, () => <LeagueHistoryPrediction>[]);
        grouped[matchId]!.add(
          LeagueHistoryPrediction(
            uid: uid,
            displayName:
                (data['displayName'] ?? userNames[uid] ?? 'Membre').toString(),
            score1Pred: (data['score1Pred'] as num?)?.toInt() ?? 0,
            score2Pred: (data['score2Pred'] as num?)?.toInt() ?? 0,
            points: (data['points'] as num?)?.toInt(),
          ),
        );

        matchMeta[matchId] = {
          'team1': (data['team1'] ?? 'Équipe 1').toString(),
          'team2': (data['team2'] ?? 'Equipe 2').toString(),
          'matchDate': (data['matchDate'] as Timestamp?)?.toDate(),
        };
      }
    }

    final history = grouped.entries.map((entry) {
      final meta = matchMeta[entry.key] ?? const <String, dynamic>{};
      final predictions = [...entry.value]
        ..sort((a, b) => a.displayName.compareTo(b.displayName));
      return LeagueHistoryMatch(
        matchId: entry.key,
        team1: (meta['team1'] ?? 'Équipe 1').toString(),
        team2: (meta['team2'] ?? 'Equipe 2').toString(),
        matchDate: meta['matchDate'] as DateTime?,
        predictions: predictions,
      );
    }).toList()
      ..sort((a, b) {
        final ad = a.matchDate ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.matchDate ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });

    final trimmed = history.take(limit).toList();
    final matchIds = trimmed.map((m) => m.matchId).toSet().toList();
    final scoreById = <String, (int?, int?)>{};
    for (var i = 0; i < matchIds.length; i += 10) {
      final chunk = matchIds.sublist(i, min(i + 10, matchIds.length));
      final snap = await _db
          .collection('matches')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in snap.docs) {
        final d = doc.data();
        final s1 = MatchModel.parseScoreField(d['score1'] ?? d['homeScore']);
        final s2 = MatchModel.parseScoreField(d['score2'] ?? d['awayScore']);
        scoreById[doc.id] = (s1, s2);
      }
    }

    return trimmed
        .map(
          (m) => LeagueHistoryMatch(
            matchId: m.matchId,
            team1: m.team1,
            team2: m.team2,
            matchDate: m.matchDate,
            predictions: m.predictions,
            resultScore1: scoreById[m.matchId]?.$1,
            resultScore2: scoreById[m.matchId]?.$2,
          ),
        )
        .toList();
  }

  /// Classement ligue filtré : sedanOnly=true → pronos Sedan uniquement
  static Future<List<LeagueStandingEntry>> leagueLeaderboardFiltered(
    List<dynamic> memberIds, {
    bool sedanOnly = false,
  }) async {
    if (!sedanOnly) return leagueLeaderboard(memberIds);

    final ids = memberIds.whereType<String>().toList();
    if (ids.isEmpty) return const [];

    final xiByUid = <String, int>{};
    final lineupPtsByUid = <String, int>{};
    final firstScorerPtsByUid = <String, int>{};
    final avatarByUid = <String, String>{};
    final userNames = await _displayNamesFromLeaderboard(
      ids,
      perfectXiOut: xiByUid,
      lineupPointsOut: lineupPtsByUid,
      firstScorerPointsOut: firstScorerPtsByUid,
      avatarUrlOut: avatarByUid,
    );

    final totals = <String, Map<String, int>>{};
    for (final uid in ids) {
      totals[uid] = {
        'points': 0,
        'exactScores': 0,
        'goodResults': 0,
        'totalPredictions': 0,
      };
    }

    for (final uid in ids) {
      final snap = await _scoredPredictionsForUid(uid);
      for (final doc in snap.docs) {
        final data = doc.data();
        final t1 = (data['team1'] ?? '').toString().toUpperCase();
        final t2 = (data['team2'] ?? '').toString().toUpperCase();
        if (!t1.contains('SEDAN') && !t2.contains('SEDAN')) continue;
        final pts = (data['points'] as num?)?.toInt() ?? 0;
        totals[uid]!['totalPredictions'] =
            totals[uid]!['totalPredictions']! + 1;
        totals[uid]!['points'] = totals[uid]!['points']! + pts;
        if (pts >= 3) {
          totals[uid]!['exactScores'] = totals[uid]!['exactScores']! + 1;
        } else if (pts >= 1) {
          totals[uid]!['goodResults'] = totals[uid]!['goodResults']! + 1;
        }
      }
    }

    final entries = ids.map((uid) {
      final t = totals[uid]!;
      return LeagueStandingEntry(
        uid: uid,
        displayName: userNames[uid] ?? 'Membre',
        points: t['points']!,
        exactScores: t['exactScores']!,
        goodResults: t['goodResults']!,
        totalPredictions: t['totalPredictions']!,
        perfectXiCount: xiByUid[uid] ?? 0,
        lineupPoints: lineupPtsByUid[uid] ?? 0,
        firstScorerPoints: firstScorerPtsByUid[uid] ?? 0,
        avatarUrl: avatarByUid[uid],
      );
    }).toList()
      ..sort(
        (a, b) => comparePronoSeasonRank(
          pointsA: a.points,
          exactA: a.exactScores,
          lineupPointsA: a.lineupPoints,
          firstScorerPointsA: a.firstScorerPoints,
          uidA: a.uid,
          pointsB: b.points,
          exactB: b.exactScores,
          lineupPointsB: b.lineupPoints,
          firstScorerPointsB: b.firstScorerPoints,
          uidB: b.uid,
        ),
      );

    return entries;
  }

  /// Duels `won` / `draw` uniquement ; groupe par adversaire.
  static Future<List<DuelRivalStat>> duelRivalStats(String uid) async {
    final snap = await _db
        .collection('prono_duels')
        .where('participantIds', arrayContains: uid)
        .limit(300)
        .get();
    final map = <String, _DuelRivalAgg>{};
    for (final doc in snap.docs) {
      final d = doc.data();
      final status = (d['status'] ?? '').toString();
      if (status != 'won' && status != 'draw') continue;
      final owner = (d['ownerUid'] ?? '').toString();
      final oppUid = (d['opponentUid'] ?? '').toString();
      if (owner.isEmpty || oppUid.isEmpty) continue;
      final isOwner = owner == uid;
      final otherUid = isOwner ? oppUid : owner;
      final otherName = isOwner
          ? (d['opponentName'] ?? 'Joueur').toString()
          : (d['ownerName'] ?? 'Joueur').toString();
      final agg = map.putIfAbsent(otherUid, () => _DuelRivalAgg(otherName));
      final winner = (d['winnerUid'] ?? '').toString();
      if (status == 'draw') {
        agg.draws++;
      } else if (winner == uid) {
        agg.wins++;
      } else if (winner.isNotEmpty) {
        agg.losses++;
      }
    }
    final list = map.entries
        .map(
          (e) => DuelRivalStat(
            opponentUid: e.key,
            opponentName: e.value.name,
            wins: e.value.wins,
            losses: e.value.losses,
            draws: e.value.draws,
          ),
        )
        .toList();
    list.sort((a, b) {
      final byPts = b.duelPoints.compareTo(a.duelPoints);
      if (byPts != 0) return byPts;
      final byWins = b.wins.compareTo(a.wins);
      if (byWins != 0) return byWins;
      return a.opponentName.compareTo(b.opponentName);
    });
    return list;
  }

  /// Même agrégat que [duelRivalStats], limité aux **amis confirmés** (`users.social.friends`).
  static Future<List<DuelRivalStat>> duelRivalStatsAmongFriends(
    String uid,
  ) async {
    final userSnap = await _db.collection('users').doc(uid).get();
    final friendIds = friendIdsFromUser(userSnap.data()).toSet();
    final all = await duelRivalStats(uid);
    if (friendIds.isEmpty) return const [];
    return all.where((r) => friendIds.contains(r.opponentUid)).toList();
  }

  /// Ligues triées par moyenne de points `prono_leaderboard` par membre.
  ///
  /// Préfère `rankingStats.memberPointsAvg` (CF / create). Si le champ manque,
  /// calcule somme ÷ effectif (éventuellement à la volée depuis le leaderboard).
  static Stream<List<TopLeagueRow>> topLeaguesByMemberPointsStream({
    int limit = 25,
  }) {
    return _db
        .collection('private_leagues')
        .orderBy('updatedAt', descending: true)
        .limit(100)
        .snapshots()
        .asyncMap((snap) async {
      final rows = <TopLeagueRow>[];
      for (final doc in snap.docs) {
        final data = doc.data();
        final memberIds =
            (data['memberIds'] as List?)?.whereType<String>().toList() ??
                const <String>[];
        final stats =
            (data['rankingStats'] as Map<String, dynamic>?) ?? const {};
        final sumRaw = stats['memberPointsSum'];
        final avgRaw = stats['memberPointsAvg'];
        final members = (stats['memberCount'] as num?)?.toInt() ??
            (data['memberCount'] as num?)?.toInt() ??
            memberIds.length;
        final int sum;
        if (sumRaw is num) {
          sum = sumRaw.toInt();
        } else {
          sum = await _sumMemberLeaderboardPoints(memberIds);
        }
        final double avg;
        if (avgRaw is num) {
          avg = avgRaw.toDouble();
        } else if (members > 0) {
          avg = sum / members;
        } else {
          avg = 0;
        }
        // Strip `code` : ne jamais le propager dans le modèle Top ligues
        // (le doc Firestore le contient encore — voir TOP_LEAGUES_HIDE_CODES.md).
        rows.add(
          TopLeagueRow(
            id: doc.id,
            name: (data['name'] ?? 'Ligue').toString(),
            memberIds: memberIds,
            memberCount: members,
            memberPointsSum: sum,
            memberPointsAvg: avg,
            avatarId: (data['avatarId'] ?? '').toString().trim(),
            avatarUrl: (data['avatarUrl'] ?? '').toString().trim(),
          ),
        );
      }
      rows.sort((a, b) {
        final byAvg = b.memberPointsAvg.compareTo(a.memberPointsAvg);
        if (byAvg != 0) return byAvg;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
      if (rows.length <= limit) return rows;
      return rows.sublist(0, limit);
    });
  }

  /// Recherche d’amis / admin : **tous les inscrits** via Cloud Function
  /// `searchUsersForFriends` (Admin SDK sur `users`).
  ///
  /// - Pseudo / prénom / nom : préfixe (insensible à la casse)
  /// - Email : correspondance **exacte** (l’email n’est jamais renvoyé au client)
  ///
  /// `users` reste privée côté rules — pas de scan client des emails.
  static Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    final cleaned = query.trim();
    if (cleaned.length < 2) return const [];

    final result = await FirebaseFunctions.instance
        .httpsCallable('searchUsersForFriends')
        .call(<String, dynamic>{'query': cleaned});

    final raw = result.data;
    final list = raw is Map ? raw['users'] : null;
    if (list is! List) return const [];

    return list
        .whereType<Map>()
        .map((row) {
          final m = Map<String, dynamic>.from(row);
          return <String, dynamic>{
            'uid': (m['uid'] ?? '').toString(),
            'displayName': m['displayName'],
            'firstName': m['firstName'],
            'lastName': m['lastName'],
            'avatarUrl': m['avatarUrl'],
          };
        })
        .where((m) => (m['uid'] as String).isNotEmpty)
        .toList();
  }

  /// Recherche admin : ligues dont le nom contient [needle] (scan des [fetchCap] dernières MAJ).
  static Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
      adminSearchLeaguesByName(
    String query, {
    int fetchCap = 400,
  }) async {
    final needle = query.trim().toLowerCase();
    if (needle.length < 2) return const [];
    final snap = await _db
        .collection('private_leagues')
        .orderBy('updatedAt', descending: true)
        .limit(fetchCap)
        .get();
    return snap.docs.where((d) {
      final m = d.data();
      final n = (m['name'] ?? '').toString().toLowerCase();
      final nk = (m['nameKey'] ?? '').toString().toLowerCase();
      return n.contains(needle) || (nk.isNotEmpty && nk.contains(needle));
    }).toList();
  }

  static String _leagueCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random();
    return List.generate(
      6,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
  }

  /// Derniers pronos **déjà scorés** (0 / 1 / 3 pts), tri par résolution.
  static Future<List<RecentPronoRow>> recentResolvedSeasonPredictions(
    String uid, {
    int limit = 10,
  }) async {
    final snap =
        await _db.collection('predictions').where('uid', isEqualTo: uid).get();
    final rough = <RecentPronoRow>[];
    for (final doc in snap.docs) {
      final d = doc.data();
      final pts = (d['points'] as num?)?.toInt();
      if (pts == null || pts < 0 || pts > 3) continue;
      final matchId = (d['matchId'] ?? '').toString();
      if (matchId.isEmpty) continue;
      DateTime ord;
      final r = d['resolvedAt'];
      if (r is Timestamp) {
        ord = r.toDate();
      } else {
        final u = d['updatedAt'];
        ord = u is Timestamp
            ? u.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);
      }
      rough.add(
        RecentPronoRow(
          matchId: matchId,
          team1: (d['team1'] ?? 'Équipe 1').toString(),
          team2: (d['team2'] ?? 'Équipe 2').toString(),
          orderDate: ord,
          predHome: (d['score1Pred'] as num?)?.toInt() ?? 0,
          predAway: (d['score2Pred'] as num?)?.toInt() ?? 0,
          resHome: null,
          resAway: null,
          pronoPoints: pts,
        ),
      );
    }
    rough.sort((a, b) => b.orderDate.compareTo(a.orderDate));
    final sliced = rough.length > limit
        ? rough.sublist(0, limit)
        : List<RecentPronoRow>.from(rough);
    final ids = sliced.map((e) => e.matchId).toList();
    final scoreById = <String, (int?, int?)>{};
    for (var i = 0; i < ids.length; i += 10) {
      final end = min(i + 10, ids.length);
      if (end <= i) break;
      final chunk = ids.sublist(i, end);
      final ms = await _db
          .collection('matches')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in ms.docs) {
        final md = doc.data();
        final s1 = MatchModel.parseScoreField(md['score1'] ?? md['homeScore']);
        final s2 = MatchModel.parseScoreField(md['score2'] ?? md['awayScore']);
        scoreById[doc.id] = (s1, s2);
      }
    }
    return [
      for (final e in sliced)
        RecentPronoRow(
          matchId: e.matchId,
          team1: e.team1,
          team2: e.team2,
          orderDate: e.orderDate,
          predHome: e.predHome,
          predAway: e.predAway,
          resHome: scoreById[e.matchId]?.$1,
          resAway: scoreById[e.matchId]?.$2,
          pronoPoints: e.pronoPoints,
        ),
    ];
  }

  /// Pronos de **cet** utilisateur, ~4 journées (~40–50 matchs).
  ///
  /// Index prévu : `predictions` `uid` ASC + `matchDate` DESC
  /// (`firestore.indexes.json`). Repli : `uid` + `updatedAt` DESC (déjà déployé).
  static Stream<List<MyPronoItem>> watchMyRecentPredictions(
    String uid, {
    int limit = 50,
  }) {
    final col = _db.collection('predictions');
    final primary = col
        .where('uid', isEqualTo: uid)
        .orderBy('matchDate', descending: true)
        .limit(limit);
    final fallback = col
        .where('uid', isEqualTo: uid)
        .orderBy('updatedAt', descending: true)
        .limit(limit);

    // `await for` + try/catch does not reliably switch when Firestore emits
    // a listen error (missing composite index). Listen `onError` does.
    return Stream<List<MyPronoItem>>.multi((listener) {
      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;
      var usedFallback = false;

      Future<void> emit(
        QuerySnapshot<Map<String, dynamic>> snap, {
        required bool sortClient,
      }) async {
        final items = await _hydrateMyPronos(snap);
        if (sortClient) {
          items.sort((a, b) => b.matchDate.compareTo(a.matchDate));
        }
        if (!listener.isClosed) listener.add(items);
      }

      void attach(
        Query<Map<String, dynamic>> query, {
        required bool sortClient,
      }) {
        sub = query.snapshots().listen(
          (snap) {
            unawaited(emit(snap, sortClient: sortClient));
          },
          onError: (Object error, StackTrace stack) {
            if (!usedFallback) {
              usedFallback = true;
              unawaited(sub?.cancel());
              attach(fallback, sortClient: true);
              return;
            }
            if (!listener.isClosed) listener.addError(error, stack);
          },
          onDone: () {
            if (!listener.isClosed) listener.close();
          },
        );
      }

      listener.onCancel = () => sub?.cancel();
      listener.onPause = () => sub?.pause();
      listener.onResume = () => sub?.resume();
      attach(primary, sortClient: false);
    });
  }

  static Future<List<MyPronoItem>> _hydrateMyPronos(
    QuerySnapshot<Map<String, dynamic>> snap,
  ) async {
    final rough = <MyPronoItem>[];
    for (final doc in snap.docs) {
      final d = doc.data();
      final s1 = d['score1Pred'];
      final s2 = d['score2Pred'];
      if (s1 == null && s2 == null) continue;
      var matchId = (d['matchId'] ?? '').toString();
      if (matchId.isEmpty) {
        final id = doc.id;
        final cut = id.lastIndexOf('_');
        if (cut > 0) matchId = id.substring(0, cut);
      }
      if (matchId.isEmpty) continue;
      DateTime matchDate;
      final md = d['matchDate'];
      if (md is Timestamp) {
        matchDate = md.toDate();
      } else {
        final u = d['updatedAt'];
        matchDate = u is Timestamp
            ? u.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);
      }
      final ptsRaw = (d['points'] as num?)?.toInt();
      final pts =
          (ptsRaw != null && ptsRaw >= 0 && ptsRaw <= 3) ? ptsRaw : null;
      rough.add(
        MyPronoItem(
          matchId: matchId,
          team1: (d['team1'] ?? 'Équipe 1').toString(),
          team2: (d['team2'] ?? 'Équipe 2').toString(),
          matchDate: matchDate,
          predHome: (s1 as num?)?.toInt() ?? 0,
          predAway: (s2 as num?)?.toInt() ?? 0,
          points: pts,
          journee: parsePronoJournee(d),
        ),
      );
    }

    final ids = rough.map((e) => e.matchId).toSet().toList();
    final extra = <String, ({
      int? s1,
      int? s2,
      int? journee,
      String? logo1,
      String? logo2,
      String? team1,
      String? team2,
      String? competition,
    })>{};
    for (var i = 0; i < ids.length; i += 10) {
      final end = min(i + 10, ids.length);
      if (end <= i) break;
      final chunk = ids.sublist(i, end);
      final ms = await _db
          .collection('matches')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      for (final doc in ms.docs) {
        final md = doc.data();
        extra[doc.id] = (
          s1: MatchModel.parseScoreField(md['score1'] ?? md['homeScore']),
          s2: MatchModel.parseScoreField(md['score2'] ?? md['awayScore']),
          journee: parsePronoJournee(md),
          logo1: (md['logo1'] as String?)?.trim(),
          logo2: (md['logo2'] as String?)?.trim(),
          team1: (md['team1'] as String?)?.trim(),
          team2: (md['team2'] as String?)?.trim(),
          competition: (md['competition'] as String?)?.trim(),
        );
      }
    }

    return [
      for (final e in rough)
        MyPronoItem(
          matchId: e.matchId,
          team1: (extra[e.matchId]?.team1?.isNotEmpty == true)
              ? extra[e.matchId]!.team1!
              : e.team1,
          team2: (extra[e.matchId]?.team2?.isNotEmpty == true)
              ? extra[e.matchId]!.team2!
              : e.team2,
          matchDate: e.matchDate,
          predHome: e.predHome,
          predAway: e.predAway,
          resHome: extra[e.matchId]?.s1,
          resAway: extra[e.matchId]?.s2,
          points: e.points,
          journee: e.journee ?? extra[e.matchId]?.journee,
          logo1: extra[e.matchId]?.logo1,
          logo2: extra[e.matchId]?.logo2,
          competition: extra[e.matchId]?.competition,
        ),
    ];
  }
}

class _DuelRivalAgg {
  final String name;
  int wins = 0;
  int losses = 0;
  int draws = 0;
  _DuelRivalAgg(this.name);
}

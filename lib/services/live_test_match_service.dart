import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'motm_vote_service.dart';
import 'seed_service.dart';

/// Sandbox admin : faux match live (score, events, MOTM, compo, stats, LA)
/// invisible pour les comptes non-admin.
///
/// Doc fixe [matchId] · `isTest: true` · compétition `TEST`.
/// Utilise `live/current` (pipeline réel) : un live prod en cours est
/// sauvegardé dans [backupDocId] puis restauré à la fin du test.
abstract final class LiveTestMatchService {
  static const matchId = 'test_admin_live';
  static const competition = 'TEST';
  static const backupDocId = 'current_backup';
  static const team1 = 'US Carton Jaune';
  static const team2 = 'Olympique Bidon';
  static const logo1 =
      'https://ui-avatars.com/api/?name=UCJ&background=1B5E20&color=fff&size=128&bold=true';
  static const logo2 =
      'https://ui-avatars.com/api/?name=OB&background=B71C1C&color=fff&size=128&bold=true';

  static const homeXi = <String>[
    'Dupont',
    'Martin',
    'Bernard',
    'Petit',
    'Robert',
    'Richard',
    'Durand',
    'Leroy',
    'Moreau',
    'Simon',
    'Laurent',
  ];
  static const awayXi = <String>[
    'Garcia',
    'David',
    'Bertrand',
    'Roux',
    'Vincent',
    'Fournier',
    'Morel',
    'Girard',
    'André',
    'Mercier',
    'Blanc',
  ];

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  static bool isTestMatchId(String? id) {
    final s = (id ?? '').trim();
    return s.startsWith('test_');
  }

  static bool isTestLiveDoc(Map<String, dynamic>? data) {
    if (data == null) return false;
    if (data['isTest'] == true) return true;
    return isTestMatchId(data['matchId']?.toString());
  }

  static bool isTestMatchDoc(Map<String, dynamic>? data, {String? id}) {
    if (isTestMatchId(id)) return true;
    if (data == null) return false;
    if (data['isTest'] == true) return true;
    final comp = (data['competition'] ?? '').toString().trim().toUpperCase();
    return comp == competition;
  }

  /// Contenu live/MOTM/rating/LA à ne pas exposer aux comptes non-admin.
  static bool isSandboxHiddenFromPublic(Map<String, dynamic>? data) =>
      isTestLiveDoc(data);

  /// Un vrai live (non-test) occupe déjà `live/current`.
  static Future<bool> hasRealLiveConflict() async {
    final snap = await _db.collection('live').doc('current').get();
    if (!snap.exists) return false;
    return !isTestLiveDoc(snap.data());
  }

  static Future<bool> hasBackup() async {
    final snap = await _db.collection('live').doc(backupDocId).get();
    return snap.exists;
  }

  /// Upsert la fiche `matches/test_admin_live` (à venir, score à 0).
  static Future<void> ensureTestMatch() async {
    final now = DateTime.now();
    await _db.collection('matches').doc(matchId).set({
      'team1': team1,
      'team2': team2,
      'logo1': logo1,
      'logo2': logo2,
      'score1': 0,
      'score2': 0,
      'scoreHome': 0,
      'scoreAway': 0,
      'date': Timestamp.fromDate(now),
      'competition': competition,
      'status': 'upcoming',
      'manual': true,
      'isTest': true,
      'streamBroadcast': false,
      'earlyPublish': false,
      'fffSeason': '',
      'ville': 'Sedan',
      'lieu': 'Stade Louis-Dugauguez (TEST)',
      'events': <dynamic>[],
      'lineupHome': _lineupPayload(coach: 'Coach Jaune', starters: homeXi),
      'lineupAway': _lineupPayload(coach: 'Coach Bidon', starters: awayXi),
      'updatedAt': FieldValue.serverTimestamp(),
      'testLabel': 'Match test admin — sandbox',
    }, SetOptions(merge: true));
  }

  /// Crée / remet la fiche puis lance le live (sans salon chat).
  /// Si un live prod tourne, il est sauvegardé dans [backupDocId].
  static Future<({bool displacedRealLive})> launchLive({
    bool resetScores = true,
  }) async {
    final displaced = await hasRealLiveConflict();
    await _backupCurrentIfNeeded();
    await ensureTestMatch();
    if (resetScores) {
      await _db.collection('matches').doc(matchId).set({
        'status': 'upcoming',
        'score1': 0,
        'score2': 0,
        'scoreHome': 0,
        'scoreAway': 0,
        'events': <dynamic>[],
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    await SeedService.startLive(
      url: '',
      team1: team1,
      team2: team2,
      matchId: matchId,
      logo1: logo1,
      logo2: logo2,
      streamBroadcast: false,
      tvBroadcast: false,
      isTest: true,
    );
    await seedLineupAndStats();
    return (displacedRealLive: displaced);
  }

  /// Compo + stats basiques sur `live/current` (pour régie / MOTM / carte).
  static Future<void> seedLineupAndStats() async {
    await _requireTestLive();
    await _db.collection('live').doc('current').set({
      'lineupHome': _lineupPayload(coach: 'Coach Jaune', starters: homeXi),
      'lineupAway': _lineupPayload(coach: 'Coach Bidon', starters: awayXi),
      'showLineupOnCard': true,
      'statsEnabled': true,
      'stats': <String, dynamic>{
        'possession1': 54,
        'possession2': 46,
        'shots1': 7,
        'shots2': 4,
        'shotsOnTarget1': 3,
        'shotsOnTarget2': 1,
        'corners1': 4,
        'corners2': 2,
        'fouls1': 8,
        'fouls2': 11,
      },
      'isTest': true,
    }, SetOptions(merge: true));
  }

  static Future<void> bumpHomeScore() async {
    final d = await _requireTestLive();
    final home = (d['scoreHome'] as int?) ?? 0;
    final away = (d['scoreAway'] as int?) ?? 0;
    await SeedService.updateLiveScore(home + 1, away);
  }

  static Future<void> bumpAwayScore() async {
    final d = await _requireTestLive();
    final home = (d['scoreHome'] as int?) ?? 0;
    final away = (d['scoreAway'] as int?) ?? 0;
    await SeedService.updateLiveScore(home, away + 1);
  }

  /// But domicile + score (events → Live Activity via Firestore pour admin).
  static Future<void> addHomeGoal({String player = 'Testeur Axel'}) async {
    final d = await _requireTestLive();
    final minute = (d['minute'] as int?) ?? 12;
    await SeedService.addGoalEvent(
      team: team1,
      player: player,
      minute: minute <= 0 ? 12 : minute,
    );
  }

  static Future<void> startChrono() async {
    await _requireTestLive();
    await SeedService.startChrono(0);
  }

  /// Vote Homme du match avec XI + banc + coach (visible admin only sur l’accueil).
  static Future<void> launchMotmVote() async {
    await _requireTestLive();
    await seedLineupAndStats();
    final live = await _requireTestLive();
    final lineup = MotmVoteService.playersFromLineups(live);
    await MotmVoteService.startVote(
      team1Name: team1,
      team2Name: team2,
      team1Players: lineup.team1Players.isNotEmpty
          ? lineup.team1Players
          : homeXi,
      team2Players: lineup.team2Players.isNotEmpty
          ? lineup.team2Players
          : awayXi,
      team1CoachName: lineup.team1Coach.isNotEmpty
          ? lineup.team1Coach
          : 'Coach Jaune',
      team2CoachName: lineup.team2Coach.isNotEmpty
          ? lineup.team2Coach
          : 'Coach Bidon',
      sponsorName: 'TEST MOTM',
      revealWinner: true,
    );
  }

  /// Termine le live test, restaure un éventuel live prod sauvegardé.
  static Future<({bool restoredRealLive})> finishLive() async {
    final snap = await _db.collection('live').doc('current').get();
    if (snap.exists && isTestLiveDoc(snap.data())) {
      await SeedService.endLiveSession();
      final restored = await _restoreBackupIfAny();
      return (restoredRealLive: restored);
    }
    await _db.collection('matches').doc(matchId).set({
      'status': 'finished',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return (restoredRealLive: false);
  }

  /// Coupe le live test (+ restore), puis supprime la fiche.
  static Future<({bool restoredRealLive})> deleteTestMatch() async {
    var restored = false;
    try {
      final snap = await _db.collection('live').doc('current').get();
      if (snap.exists && isTestLiveDoc(snap.data())) {
        final r = await finishLive();
        restored = r.restoredRealLive;
      }
    } catch (e) {
      debugPrint('LiveTestMatchService end before delete: $e');
    }
    try {
      await _db.collection('matches').doc(matchId).delete();
    } catch (e) {
      debugPrint('LiveTestMatchService delete match: $e');
    }
    return (restoredRealLive: restored);
  }

  static Future<bool> matchExists() async {
    final snap = await _db.collection('matches').doc(matchId).get();
    return snap.exists;
  }

  static bool liveIsThisTest(Map<String, dynamic>? liveData) {
    return isTestLiveDoc(liveData);
  }

  static Map<String, dynamic> _lineupPayload({
    required String coach,
    required List<String> starters,
  }) {
    return {
      'coach': coach,
      'starters': List<String>.from(starters),
      'substitutes': <String>['Remplaçant A', 'Remplaçant B'],
    };
  }

  static Future<Map<String, dynamic>> _requireTestLive() async {
    final snap = await _db.collection('live').doc('current').get();
    if (!snap.exists || !isTestLiveDoc(snap.data())) {
      throw StateError('Aucun match test en live — lance « Passer en LIVE ».');
    }
    return snap.data()!;
  }

  static Future<void> _backupCurrentIfNeeded() async {
    final snap = await _db.collection('live').doc('current').get();
    if (!snap.exists) return;
    if (isTestLiveDoc(snap.data())) return;
    final data = Map<String, dynamic>.from(snap.data()!);
    data['_backedUpAt'] = FieldValue.serverTimestamp();
    data['_backupReason'] = 'admin_test_match';
    await _db.collection('live').doc(backupDocId).set(data);
  }

  /// Restaure `live/current` depuis [backupDocId]. Retourne true si restauré.
  /// Flag `_restoredFromBackup` pour que Functions ne renvoie pas le kickoff FCM.
  static Future<bool> _restoreBackupIfAny() async {
    final backup = await _db.collection('live').doc(backupDocId).get();
    if (!backup.exists) return false;
    final data = Map<String, dynamic>.from(backup.data() ?? {});
    data.remove('_backedUpAt');
    data.remove('_backupReason');
    data['_restoredFromBackup'] = true;
    await _db.collection('live').doc('current').set(data);
    await backup.reference.delete();
    try {
      await _db.collection('live').doc('current').update({
        '_restoredFromBackup': FieldValue.delete(),
      });
    } catch (e) {
      debugPrint('LiveTestMatchService clear restore flag: $e');
    }
    return true;
  }
}

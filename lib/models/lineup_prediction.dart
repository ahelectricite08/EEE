import 'package:cloud_firestore/cloud_firestore.dart';

/// Prono XI Sedan — `lineup_predictions/{matchId_uid}`.
///
/// Fenêtre (défaut documenté) :
/// - **ouvre** 7 jours avant le coup d’envoi ;
/// - **ferme** 24 h (1 journée) avant le coup d’envoi, ou dès publication
///   de la compo officielle Sedan (≥11 titulaires) ;
/// - `now ∈ [kickoff − 7j, kickoff − 1j)` ;
/// - un direct lancé sur un match ne ferme pas les autres ;
/// - scoring Cloud Function idempotent (`awarded`) à la publication de la compo.
class LineupPrediction {
  static const int requiredPlayers = 11;

  /// Même ouverture que le prono score : 7 jours avant le coup d’envoi.
  static const Duration openBeforeKickoff = Duration(days: 7);

  /// Anti-triche : plus de saisie à partir de 24 h avant le coup d’envoi.
  static const Duration lockBeforeKickoff = Duration(hours: 24);

  /// Copy FR unique — client, « Comment ça marche », admin.
  static const String lockWindowLabel = '24 h avant le match';
  static const String lockReasonLabel =
      'La compo se ferme 1 journée avant le coup d’envoi.';
  static const String openWindowLabel = '7 jours avant le match';

  static DateTime openAt(DateTime kickoff) =>
      kickoff.subtract(openBeforeKickoff);

  static DateTime lockAt(DateTime kickoff) =>
      kickoff.subtract(lockBeforeKickoff);

  /// `now ∈ [kickoff − 7j, kickoff − 1j)`.
  static bool isWindowOpen(DateTime kickoff, {DateTime? now}) {
    final t = now ?? DateTime.now();
    return !t.isBefore(openAt(kickoff)) && t.isBefore(lockAt(kickoff));
  }

  static bool isTooEarly(DateTime kickoff, {DateTime? now}) {
    final t = now ?? DateTime.now();
    return t.isBefore(openAt(kickoff));
  }

  /// Compte à rebours jusqu’au verrou — pas le libellé fixe « 24 h ».
  static String lockCountdownLabel(
    DateTime kickoff, {
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final lock = lockAt(kickoff);
    if (!t.isBefore(lock)) return 'La composition est verrouillée.';
    final left = lock.difference(t);
    final days = left.inDays;
    final hours = left.inHours.remainder(24);
    final minutes = left.inMinutes.remainder(60);
    final tail = 'avant que la composition se verrouille.';
    if (days >= 1) {
      if (hours <= 0) {
        return days == 1 ? 'Plus que 1 j $tail' : 'Plus que $days j $tail';
      }
      return 'Plus que $days j $hours h $tail';
    }
    if (left.inHours >= 1) {
      if (minutes <= 0) {
        return left.inHours == 1
            ? 'Plus que 1 h $tail'
            : 'Plus que ${left.inHours} h $tail';
      }
      return 'Plus que ${left.inHours} h $minutes min $tail';
    }
    if (left.inMinutes <= 1) {
      return 'Plus qu’une minute $tail';
    }
    return 'Plus que ${left.inMinutes} min $tail';
  }

  /// 9/11 → +1, 10/11 → +2, 11/11 → +3
  static int pointsForMatches(int matched) {
    if (matched >= 11) return 3;
    if (matched >= 10) return 2;
    if (matched >= 9) return 1;
    return 0;
  }

  // L’XP du XI vient en plus de ces points, mais elle est administrable :
  // voir `PronoXpScale`, qui lit `app_settings/xp_config`.

  final String id;
  final String matchId;
  final String uid;
  final String displayName;
  final List<String> playerNames;
  final List<String> playerIds;
  final bool awarded;
  final int? points;
  final int? matchedCount;
  final DateTime? updatedAt;
  final DateTime? awardedAt;

  const LineupPrediction({
    required this.id,
    required this.matchId,
    required this.uid,
    required this.displayName,
    required this.playerNames,
    this.playerIds = const [],
    this.awarded = false,
    this.points,
    this.matchedCount,
    this.updatedAt,
    this.awardedAt,
  });

  static String docId(String matchId, String uid) => '${matchId}_$uid';

  bool get isComplete =>
      playerNames.where((e) => e.trim().isNotEmpty).length >= requiredPlayers;

  factory LineupPrediction.fromMap(
    Map<String, dynamic>? d, {
    String? id,
  }) {
    final m = d ?? const <String, dynamic>{};
    DateTime? ts(dynamic v) => v is Timestamp ? v.toDate() : null;
    final names = <String>[];
    final rawNames = m['playerNames'];
    if (rawNames is List) {
      for (final e in rawNames) {
        final n = e.toString().trim();
        if (n.isNotEmpty) names.add(n);
      }
    }
    final ids = <String>[];
    final rawIds = m['playerIds'];
    if (rawIds is List) {
      for (final e in rawIds) {
        final n = e.toString().trim();
        if (n.isNotEmpty) ids.add(n);
      }
    }
    final pts = m['points'];
    final matched = m['matchedCount'];
    return LineupPrediction(
      id: id ?? (m['id'] ?? '').toString(),
      matchId: (m['matchId'] ?? '').toString(),
      uid: (m['uid'] ?? '').toString(),
      displayName: (m['displayName'] ?? '').toString(),
      playerNames: names,
      playerIds: ids,
      awarded: m['awarded'] == true,
      points: pts is num ? pts.toInt() : null,
      matchedCount: matched is num ? matched.toInt() : null,
      updatedAt: ts(m['updatedAt']),
      awardedAt: ts(m['awardedAt']),
    );
  }

  Map<String, dynamic> toUserWriteMap() => {
        'matchId': matchId,
        'uid': uid,
        'displayName': displayName.trim().isEmpty ? 'Membre' : displayName.trim(),
        'playerNames': playerNames
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .take(requiredPlayers)
            .toList(),
        'playerIds': playerIds.take(requiredPlayers).toList(),
        'awarded': false,
        // Client never owns scoring fields — omit/delete so rules see points == null.
        'points': FieldValue.delete(),
        'matchedCount': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      };
}

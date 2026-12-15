import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/sedan_squad.dart';
import '../utils/match_competition.dart';

/// Effectif Sedan — lecture publique, écriture admin.
///
/// - R1 : `app_config/sedan_squad` (existant — XI probable / prono / live R1)
/// - R2 : `app_config/sedan_squad_r2` (live réserve + photos)
class SedanSquadService {
  SedanSquadService._();

  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// R2 si compétition / id réserve, sinon R1 (coupes 1ʳᵉ équipe incluses).
  static SedanSquadTeam teamForMatch({
    String? competition,
    String? matchId,
  }) {
    return MatchCompetition.isReserveOrR2(competition, matchId: matchId)
        ? SedanSquadTeam.r2
        : SedanSquadTeam.r1;
  }

  static SedanSquadTeam teamForLive(Map<String, dynamic> live) => teamForMatch(
        competition: (live['competition'] ?? '').toString(),
        matchId: (live['matchId'] ?? '').toString(),
      );

  static DocumentReference<Map<String, dynamic>> configRef([
    SedanSquadTeam team = SedanSquadTeam.r1,
  ]) =>
      _db.collection('app_config').doc(team.firestoreDocId);

  static Stream<SedanSquad> watch([SedanSquadTeam team = SedanSquadTeam.r1]) {
    return configRef(team).snapshots().map(
          (snap) => SedanSquad.fromMap(snap.data(), fallbackTeam: team),
        );
  }

  static Future<SedanSquad> get([SedanSquadTeam team = SedanSquadTeam.r1]) async {
    final snap = await configRef(team).get();
    return SedanSquad.fromMap(snap.data(), fallbackTeam: team);
  }

  static Future<void> save(
    SedanSquad squad, {
    SedanSquadTeam? team,
  }) async {
    final t = team ?? squad.team;
    final payload = {
      ...squad.toFirestoreMap(),
      'team': t.name,
    };
    await configRef(t).set(payload, SetOptions(merge: true));
  }

  static const int maxPhotoBytes = 2 * 1024 * 1024;

  /// Portrait joueur → Storage `{folder}/{id}.jpg` — URL publique.
  static Future<String> uploadPlayerPhoto({
    required String playerId,
    required Uint8List bytes,
    required String extension,
    SedanSquadTeam team = SedanSquadTeam.r1,
  }) async {
    if (bytes.isEmpty) throw StateError('photo_empty');
    if (bytes.length > maxPhotoBytes) throw StateError('photo_too_large');
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) throw StateError('not_authenticated');

    final ext = extension.toLowerCase().replaceAll('.', '');
    final safeExt = switch (ext) {
      'jpg' || 'jpeg' => 'jpg',
      'png' => 'png',
      'webp' => 'webp',
      _ => throw StateError('photo_format'),
    };
    final contentType = switch (safeExt) {
      'jpg' => 'image/jpeg',
      'webp' => 'image/webp',
      _ => 'image/png',
    };
    final safeId = playerId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    if (safeId.isEmpty) throw StateError('photo_player');

    final ref = FirebaseStorage.instance
        .ref('${team.storageFolder}/$safeId.$safeExt');
    await ref.putData(
      bytes,
      SettableMetadata(
        contentType: contentType,
        customMetadata: {
          'playerId': playerId,
          'team': team.name,
          'updatedBy': uid,
        },
      ),
    );
    return ref.getDownloadURL();
  }

  static String newPlayerId(String name) {
    final slug = name
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9àâäéèêëïîôùûüç]+', caseSensitive: false), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    final base = slug.isEmpty ? 'player' : slug;
    final suffix = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return '${base}_$suffix';
  }

  /// Ajoute (ou ignore si doublon nom) un joueur / coach manuel.
  static Future<SedanSquadPlayer> addManualPlayer({
    required String name,
    int? number,
    String? position,
    SedanSquadRole role = SedanSquadRole.player,
    SedanSquadTeam team = SedanSquadTeam.r1,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw StateError('player_name');
    final current = await get(team);
    final existing = current.playerByExactName(trimmed);
    if (existing != null) return existing;
    final rawPos = (position ?? '').trim();
    final resolvedRole = role == SedanSquadRole.coach ||
            SedanSquadPositions.isStaffPosition(rawPos)
        ? SedanSquadRole.coach
        : SedanSquadRole.player;
    final player = SedanSquadPlayer(
      id: newPlayerId(trimmed),
      name: trimmed,
      number: (number != null && number > 0) ? number : null,
      position: rawPos.isEmpty
          ? (resolvedRole == SedanSquadRole.coach ? 'Entraîneur' : null)
          : (resolvedRole == SedanSquadRole.coach
              ? rawPos
              : rawPos.toUpperCase()),
      manual: true,
      role: resolvedRole,
    );
    await save(
      SedanSquad(
        players: [...current.players, player],
        team: team,
        source: current.source,
        syncedAt: current.syncedAt,
      ),
      team: team,
    );
    return player;
  }

  /// Sync admin : scrape cs-sedan.fr/effectifs → Storage + Firestore R1/R2.
  static Future<Map<String, dynamic>> syncFromClubSite({
    bool uploadPhotos = true,
  }) async {
    final callable = FirebaseFunctions.instanceFor(region: 'europe-west1')
        .httpsCallable(
      'syncSedanEffectifs',
      options: HttpsCallableOptions(timeout: const Duration(minutes: 3)),
    );
    final res = await callable.call(<String, dynamic>{
      'uploadPhotos': uploadPhotos,
    });
    final data = res.data;
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    return const <String, dynamic>{};
  }
}

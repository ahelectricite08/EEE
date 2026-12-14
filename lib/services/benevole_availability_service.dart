import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/benevole_availability.dart';
import '../models/benevole_skill_catalog.dart';
import 'user_service.dart';

/// Dispos bénévoles dans Firestore (`benevole_events`), même projet que l’app.
class BenevoleAvailabilityException implements Exception {
  final String message;
  const BenevoleAvailabilityException(this.message);
  @override
  String toString() => message;
}

class BenevoleAvailabilityService {
  BenevoleAvailabilityService._();
  static final instance = BenevoleAvailabilityService._();

  static const _horizon = Duration(hours: 36);

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Future<BenevoleAvailabilityBoard> loadBoard() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const BenevoleAvailabilityException(
        'Reconnecte-toi pour voir les dispos.',
      );
    }
    final userSnap = await _db.collection('users').doc(user.uid).get();
    final data = userSnap.data() ?? <String, dynamic>{};
    final roles = UserService.parseRolesFromData(data);
    if (!roles.contains(UserRole.teamDvcr) && !roles.contains(UserRole.admin)) {
      throw const BenevoleAvailabilityException('Réservé à la Team DVCR.');
    }

    final eventsSnap = await _db
        .collection('benevole_events')
        .where('published', isEqualTo: true)
        .get();
    final profilSnap =
        await _db.collection('benevole_profils').doc(user.uid).get();
    final myPostes = _stringList(profilSnap.data()?['postes']);
    final now = DateTime.now();
    final rows = eventsSnap.docs
        .where((doc) => _visible(doc.data(), now))
        .toList();
    rows.sort((a, b) {
      final ad = _kickoff(a.data());
      final bd = _kickoff(b.data());
      if (ad == null && bd == null) return a.id.compareTo(b.id);
      if (ad == null) return 1;
      if (bd == null) return -1;
      return ad.compareTo(bd);
    });

    final matches = <Map<String, dynamic>>[];
    for (final doc in rows) {
      final raw = doc.data();
      final mineSnap =
          await doc.reference.collection('reponses').doc(user.uid).get();
      final mine = mineSnap.data();
      String? assignment;
      if (raw['planningVisible'] == true) {
        assignment = await _myAssignment(doc.reference, user.uid);
      }
      matches.add({
        'id': doc.id,
        'putId': doc.id,
        'title': (raw['title'] ?? '').toString(),
        'homeTeam': (raw['homeTeam'] ?? '').toString(),
        'awayTeam': (raw['awayTeam'] ?? '').toString(),
        'kickoffAt': _kickoff(raw)?.toUtc().toIso8601String(),
        'venue': (raw['venue'] ?? '').toString(),
        'city': (raw['city'] ?? '').toString(),
        'competition': (raw['competition'] ?? '').toString(),
        'round': (raw['round'] ?? '').toString(),
        'extraInfo': (raw['extraInfo'] ?? '').toString(),
        'open': raw['open'] == true,
        'posts': _postNames(raw['posts']),
        'status': mine == null ? null : mine['status'],
        'wishes': mine == null ? const <String>[] : _stringList(mine['wishes']),
        'assignment': assignment,
      });
    }

    final email = (user.email ?? data['email'] ?? '').toString().trim();
    return BenevoleAvailabilityBoard.fromMap({
      'email': email,
      'posts': BenevoleSkillCatalog.names,
      'myPostes': myPostes,
      'matches': matches,
    });
  }

  Future<void> submit({
    required String matchId,
    required String status,
    List<String> wishes = const [],
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const BenevoleAvailabilityException(
        'Reconnecte-toi pour envoyer ta dispo.',
      );
    }
    final normalized = status.toUpperCase();
    if (normalized != BenevolePresenceStatus.present &&
        normalized != BenevolePresenceStatus.absent) {
      throw const BenevoleAvailabilityException('Choisis Présent ou Absent.');
    }
    final userSnap = await _db.collection('users').doc(user.uid).get();
    final data = userSnap.data() ?? <String, dynamic>{};
    final eventSnap =
        await _db.collection('benevole_events').doc(matchId).get();
    if (!eventSnap.exists) {
      throw const BenevoleAvailabilityException('Événement introuvable.');
    }
    final event = eventSnap.data() ?? <String, dynamic>{};
    if (event['published'] != true || event['open'] != true) {
      throw const BenevoleAvailabilityException(
        'Cet événement n’accepte plus les disponibilités.',
      );
    }
    final cleanWishes = normalized == BenevolePresenceStatus.absent
        ? <String>[]
        : _dedupe(wishes, max: 3);
    final ref = _db
        .collection('benevole_events')
        .doc(matchId)
        .collection('reponses')
        .doc(user.uid);
    final existing = await ref.get();
    final payload = <String, dynamic>{
      'uid': user.uid,
      'email': (user.email ?? data['email'] ?? '').toString().trim(),
      'displayName': _displayName(data, user),
      'status': normalized,
      'wishes': cleanWishes,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (!existing.exists) {
      payload['createdAt'] = FieldValue.serverTimestamp();
    }
    await ref.set(payload, SetOptions(merge: true));
  }

  Future<List<String>> loadMyPostes() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const BenevoleAvailabilityException(
        'Reconnecte-toi pour voir tes postes.',
      );
    }
    final userSnap = await _db.collection('users').doc(user.uid).get();
    final roles = UserService.parseRolesFromData(userSnap.data());
    if (!roles.contains(UserRole.teamDvcr) && !roles.contains(UserRole.admin)) {
      throw const BenevoleAvailabilityException('Réservé à la Team DVCR.');
    }
    final profilSnap =
        await _db.collection('benevole_profils').doc(user.uid).get();
    final allowed = BenevoleSkillCatalog.names.toSet();
    return _stringList(profilSnap.data()?['postes'])
        .where(allowed.contains)
        .toList();
  }

  Future<void> savePostes(List<String> postes) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw const BenevoleAvailabilityException(
        'Reconnecte-toi pour enregistrer tes postes.',
      );
    }
    final userSnap = await _db.collection('users').doc(user.uid).get();
    final data = userSnap.data() ?? <String, dynamic>{};
    final allowed = BenevoleSkillCatalog.names.toSet();
    final clean = _dedupe(postes).where(allowed.contains).take(30).toList();
    await _db.collection('benevole_profils').doc(user.uid).set({
      'uid': user.uid,
      'email': (user.email ?? data['email'] ?? '').toString().trim(),
      'displayName': _displayName(data, user),
      'postes': clean,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<String?> _myAssignment(DocumentReference<Map<String, dynamic>> event, String uid) async {
    try {
      final snap = await event.collection('affectations').get();
      String? single;
      for (final doc in snap.docs) {
        final data = doc.data();
        if ((data['userId'] ?? '').toString() != uid) continue;
        final post = (data['postName'] ?? '').toString().trim();
        if (post.isEmpty) continue;
        single ??= post;
      }
      return single;
    } catch (_) {
      return null;
    }
  }

  bool _visible(Map<String, dynamic> data, DateTime now) {
    if (data['published'] != true || data['open'] != true) return false;
    final kick = _kickoff(data);
    if (kick == null) return true;
    return !kick.isBefore(now.subtract(_horizon));
  }

  DateTime? _kickoff(Map<String, dynamic> data) {
    final raw = data['kickoffAt'];
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String && raw.trim().isNotEmpty) return DateTime.tryParse(raw.trim());
    return null;
  }

  String _displayName(Map<String, dynamic> data, User user) {
    final direct = (data['displayName'] ?? '').toString().trim();
    final both =
        '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim();
    final authName = (user.displayName ?? '').trim();
    final raw = direct.isNotEmpty
        ? direct
        : both.isNotEmpty
            ? both
            : authName.isNotEmpty
                ? authName
                : (user.email ?? 'Bénévole').trim();
    return raw.length <= 80 ? raw : raw.substring(0, 80);
  }

  List<String> _stringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  List<String> _postNames(dynamic raw) {
    if (raw is! List) return const [];
    final names = <String>[];
    for (final item in raw) {
      if (item is Map) {
        final name = (item['name'] ?? '').toString().trim();
        if (name.isNotEmpty) names.add(name);
      } else {
        final name = item.toString().trim();
        if (name.isNotEmpty) names.add(name);
      }
    }
    return names;
  }

  List<String> _dedupe(List<String> raw, {int? max}) {
    final out = <String>[];
    final seen = <String>{};
    for (final item in raw) {
      final name = item.trim();
      if (name.isEmpty) continue;
      final key = name.toLowerCase();
      if (!seen.add(key)) continue;
      out.add(name);
      if (max != null && out.length >= max) break;
    }
    return out;
  }

  static String friendlyError(Object e) {
    if (e is BenevoleAvailabilityException) return e.message;
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'Réservé à la Team DVCR.';
        case 'unauthenticated':
          return 'Reconnecte-toi pour envoyer ta dispo.';
        case 'unavailable':
          return 'Réseau indisponible. Réessaie.';
        default:
          final msg = (e.message ?? '').trim();
          if (msg.isNotEmpty) return msg;
      }
    }
    return 'Impossible d’envoyer la dispo.';
  }
}

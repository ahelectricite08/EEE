import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/tribune_hub.dart';

/// Ce que le hub lit d’un coup : salons, dernier message de chacun, top XP.
class TribuneSnapshot {
  final List<TribuneSalonSummary> salons;
  final List<TribuneSupporter> supporters;

  const TribuneSnapshot({required this.salons, required this.supporters});

  static const empty = TribuneSnapshot(salons: [], supporters: []);
}

/// Lectures ponctuelles uniquement (Android petite RAM) : aucun listener par
/// salon. Seul le fil de la carte « En direct » écoute, limité à 3 messages.
class TribuneRepository {
  TribuneRepository._();
  static final TribuneRepository instance = TribuneRepository._();

  static const Duration _maxAge = Duration(minutes: 3);

  /// Échantillon du salon Général servant au top supporters.
  static const int _sampleSize = 40;

  /// Le dernier message peut être masqué : on en lit deux.
  static const int _previewSize = 2;

  static const String _seenPrefix = 'tribune_seen_v1_';

  static CollectionReference<Map<String, dynamic>> get _salons =>
      FirebaseFirestore.instance.collection('chat_salons');

  TribuneSnapshot? _cache;
  DateTime? _loadedAt;
  Future<TribuneSnapshot>? _inflight;

  /// Dernier salon ouvert (y compris après un changement d’onglet dans le fil).
  String? lastRoomId;

  void noteOpenRoom(String salonId) {
    lastRoomId = salonId;
  }

  TribuneSnapshot? get cached => _cache;

  Future<TribuneSnapshot> load({bool force = false}) {
    final at = _loadedAt;
    final cache = _cache;
    if (!force &&
        cache != null &&
        at != null &&
        DateTime.now().difference(at) < _maxAge) {
      return Future.value(cache);
    }
    return _inflight ??= _load().whenComplete(() => _inflight = null);
  }

  Future<TribuneSnapshot> _load() async {
    final snap = await _salons.orderBy('order').get();
    final salons = visibleTribuneSalons([
      for (final d in snap.docs) TribuneSalon.fromMap(d.id, d.data()),
    ]);
    final recent = await Future.wait([
      for (final s in salons)
        _recentMessages(
          s.id,
          s.id == 'general' ? _sampleSize : _previewSize,
        ),
    ]);
    final summaries = <TribuneSalonSummary>[
      for (var i = 0; i < salons.length; i++)
        _summaryOf(salons[i], recent[i]),
    ];
    final result = TribuneSnapshot(
      salons: summaries,
      supporters: tribuneTopSupporters(recent.expand((m) => m)),
    );
    _cache = result;
    _loadedAt = DateTime.now();
    return result;
  }

  /// Au retour d’un salon : une lecture pour rafraîchir sa seule carte.
  Future<TribuneSalonSummary?> refreshSalon(TribuneSalon salon) async {
    try {
      final msgs = await _recentMessages(salon.id, _previewSize);
      final summary = _summaryOf(salon, msgs);
      final cache = _cache;
      if (cache != null) {
        _cache = TribuneSnapshot(
          salons: [
            for (final s in cache.salons)
              s.salon.id == salon.id ? summary : s,
          ],
          supporters: cache.supporters,
        );
      }
      return summary;
    } catch (e) {
      debugPrint('[Tribune] refreshSalon ${salon.id}: $e');
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> _recentMessages(
    String salonId,
    int limit,
  ) async {
    try {
      final q = await _salons
          .doc(salonId)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .limit(limit)
          .get();
      return [for (final d in q.docs) d.data()];
    } catch (e) {
      debugPrint('[Tribune] messages $salonId: $e');
      return const [];
    }
  }

  static TribuneSalonSummary _summaryOf(
    TribuneSalon salon,
    List<Map<String, dynamic>> msgs,
  ) {
    for (final m in msgs) {
      if (!tribuneIsVisibleMessage(m)) continue;
      final ts = m['createdAt'];
      return TribuneSalonSummary(
        salon: salon,
        lastAuthor: tribuneAuthorName(m),
        lastText: (m['text'] ?? '').toString().trim(),
        lastUid: (m['uid'] ?? '').toString(),
        lastAt: ts is Timestamp ? ts.toDate() : null,
      );
    }
    return TribuneSalonSummary(salon: salon);
  }

  /// Fil de la carte « En direct » : les 3 derniers messages du salon.
  Stream<List<TribuneTickerMessage>> watchTicker(String salonId) {
    return _salons
        .doc(salonId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(3)
        .snapshots()
        .map((q) => [
              for (final d in q.docs)
                if (tribuneIsVisibleMessage(d.data()))
                  TribuneTickerMessage(
                    author: tribuneAuthorName(d.data()),
                    text: (d.data()['text'] ?? '').toString().trim(),
                    at: (d.data()['createdAt'] as Timestamp?)?.toDate(),
                    moderation: d.data()['isModerationNotice'] == true,
                  ),
            ]);
  }

  // ── Dernière visite par salon (local, pastille « nouveau ») ──────────────

  static Future<Map<String, DateTime>> seenAll(Iterable<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final id in ids)
        if (prefs.getInt('$_seenPrefix$id') case final ms?)
          id: DateTime.fromMillisecondsSinceEpoch(ms),
    };
  }

  static Future<void> markSeen(String salonId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      '$_seenPrefix$salonId',
      DateTime.now().millisecondsSinceEpoch,
    );
  }
}

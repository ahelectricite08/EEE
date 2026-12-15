import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'live_state_service.dart';

/// Sons live (jingles) — signal Firestore `live/current.sfx`.
///
/// Désactivé : le jingle « but » (`but_cssa.mp3`) n’est plus joué
/// (ni auto à l’ajout de but, ni bouton staff, ni signal Firestore).
/// L’API reste pour ne pas casser radio / bootstrap.
class LiveSfxService extends ChangeNotifier {
  LiveSfxService._();
  static final LiveSfxService instance = LiveSfxService._();

  static const assetBut = 'sounds/but_cssa.mp3';
  static const maxAge = Duration(seconds: 15);
  /// Durée visuelle de secours si onPlayerComplete ne fire pas (~durée clip).
  static const fallbackPlaying = Duration(seconds: 10);

  /// Coupe toute lecture SFX live (but inclus).
  static const bool enabled = false;

  AudioPlayer? _player;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  StreamSubscription<void>? _completeSub;
  String? _lastPlayedKey;
  DateTime? _skipFirestoreUntil;
  bool _started = false;
  bool _playing = false;
  String? _playingId;
  Timer? _playingFallback;

  bool get isPlaying => _playing;
  String? get playingId => _playingId;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    _sub = LiveStateService.watchCurrentSnapshots().listen(
      _onSnap,
      onError: (_) {},
    );
  }

  Future<AudioPlayer> _ensurePlayer() async {
    final existing = _player;
    if (existing != null) return existing;
    final player = AudioPlayer();
    _player = player;
    try {
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(1.0);
    } catch (_) {}
    _completeSub?.cancel();
    _completeSub = player.onPlayerComplete.listen((_) {
      _setPlaying(false);
    });
    return player;
  }

  /// Lecture locale immédiate (staff) — volume média système, pas le publish WHIP.
  Future<void> playLocalImmediate(String id) async {
    if (!enabled) return;
    await start();
    final sfxId = id.trim().toLowerCase();
    if (sfxId != 'but') return;
    // Évite le double play quand le snapshot Firestore revient juste après.
    _skipFirestoreUntil = DateTime.now().add(const Duration(seconds: 20));
    await _playAsset(sfxId);
  }

  void _onSnap(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!enabled) return;
    if (!snap.exists) return;
    final data = snap.data();
    if (data == null) return;
    unawaited(_maybePlay(data['sfx']));
  }

  Future<void> _maybePlay(dynamic raw) async {
    if (!enabled) return;
    if (raw is! Map) return;
    final id = (raw['id'] ?? '').toString().trim().toLowerCase();
    if (id.isEmpty || id != 'but') return;

    DateTime? at;
    final atRaw = raw['at'];
    if (atRaw is Timestamp) {
      at = atRaw.toDate();
    } else if (atRaw is DateTime) {
      at = atRaw;
    } else if (atRaw is int) {
      at = DateTime.fromMillisecondsSinceEpoch(atRaw);
    }
    if (at == null) return;

    final age = DateTime.now().difference(at);
    if (age.isNegative) {
      if (age.abs() > const Duration(seconds: 5)) return;
    } else if (age > maxAge) {
      return;
    }

    final key = '$id@${at.millisecondsSinceEpoch}';
    if (_lastPlayedKey == key) return;

    final skipUntil = _skipFirestoreUntil;
    if (skipUntil != null && DateTime.now().isBefore(skipUntil)) {
      _lastPlayedKey = key;
      return;
    }

    _lastPlayedKey = key;
    await _playAsset(id);
  }

  Future<void> _playAsset(String id) async {
    if (!enabled) return;
    if (id != 'but') return;
    try {
      final player = await _ensurePlayer();
      await player.stop();
      _setPlaying(true, id: id);
      await player.play(AssetSource(assetBut));
      _playingFallback?.cancel();
      _playingFallback = Timer(fallbackPlaying, () {
        if (_playing) _setPlaying(false);
      });
    } catch (e) {
      _setPlaying(false);
      debugPrint('LiveSfx play error: $e');
    }
  }

  void _setPlaying(bool value, {String? id}) {
    _playing = value;
    _playingId = value ? (id ?? _playingId) : null;
    if (!value) {
      _playingFallback?.cancel();
      _playingFallback = null;
    }
    notifyListeners();
  }

  /// Coupe le jingle en cours (libère AVAudioSession avant WHIP/WebRTC).
  Future<void> stopPlayback() async {
    try {
      await _player?.stop();
    } catch (_) {}
    _setPlaying(false);
  }

  Future<void> shutdown() async {
    _playingFallback?.cancel();
    await _completeSub?.cancel();
    _completeSub = null;
    await _sub?.cancel();
    _sub = null;
    _started = false;
    try {
      await _player?.dispose();
    } catch (_) {}
    _player = null;
  }
}

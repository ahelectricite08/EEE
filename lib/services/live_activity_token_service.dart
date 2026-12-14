import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Enregistre le push token ActivityKit + FCM iOS pour mises à jour
/// Live Activity en arrière-plan (`apns-push-type: liveactivity`).
///
/// Cache local + retry : le token ActivityKit arrive souvent après createActivity,
/// et le FCM / auth peuvent être absents un instant — on rejoue dès qu'ils sont prêts.
///
/// Compte connecté : `live_activity_tokens/{uid}`.
/// Invité : `live_activity_tokens/g_…` pour que le STOP Direct envoie
/// `event: end` même si l’app est tuée (sinon la carte reste sur l’écran verrouillé).
class LiveActivityTokenService {
  LiveActivityTokenService._();

  static const collection = 'live_activity_tokens';
  static const _installPref = 'dvcr_la_install_id';
  static final _guestIdRe = RegExp(r'^g_[0-9a-f]{20,64}$');

  static String? _pendingActivityId;
  static String? _pendingActivityToken;
  static String? _pendingMatchId;
  static StreamSubscription<String>? _fcmRefreshSub;
  static StreamSubscription<User?>? _authSub;
  static bool _flushInFlight = false;

  static void ensureListeners() {
    if (kIsWeb || !Platform.isIOS) return;
    _fcmRefreshSub ??= FirebaseMessaging.instance.onTokenRefresh.listen((_) {
      unawaited(flushPending());
    });
    _authSub ??= FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) unawaited(flushPending());
    });
  }

  static Future<void> register({
    required String activityId,
    required String activityToken,
    String matchId = '',
  }) async {
    if (kIsWeb || !Platform.isIOS) return;
    final token = activityToken.trim();
    if (token.isEmpty || activityId.trim().isEmpty) return;

    ensureListeners();
    _pendingActivityId = activityId.trim();
    _pendingActivityToken = token;
    _pendingMatchId = matchId.trim();
    await flushPending();
  }

  /// Rejoue l'écriture Firestore si un token ActivityKit est en attente.
  static Future<void> flushPending() async {
    if (kIsWeb || !Platform.isIOS || _flushInFlight) return;
    final activityId = _pendingActivityId;
    final token = _pendingActivityToken;
    if (activityId == null ||
        activityId.isEmpty ||
        token == null ||
        token.isEmpty) {
      return;
    }

    _flushInFlight = true;
    try {
      final user = FirebaseAuth.instance.currentUser;
      final guestId = await _installDocId();

      String fcmToken = '';
      for (var i = 0; i < 4; i++) {
        try {
          fcmToken =
              (await FirebaseMessaging.instance.getToken())?.trim() ?? '';
        } catch (e) {
          debugPrint('DVCR LA token: FCM getToken $e');
        }
        if (fcmToken.isNotEmpty) break;
        await Future<void>.delayed(Duration(milliseconds: 400 + i * 350));
      }
      if (fcmToken.isEmpty) {
        debugPrint('DVCR LA token: pending (no FCM token)');
        return;
      }

      final docId = user?.uid ?? guestId;
      await FirebaseFirestore.instance.collection(collection).doc(docId).set({
        'uid': docId,
        'activityId': activityId,
        'activityToken': token,
        'fcmToken': fcmToken,
        'matchId': _pendingMatchId ?? '',
        'platform': 'ios',
        'guest': user == null,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (user != null && guestId != docId) {
        try {
          await FirebaseFirestore.instance.collection(collection).doc(guestId).delete();
        } catch (_) {}
      }
      debugPrint('DVCR LA token: registered for $docId');
    } catch (e) {
      debugPrint('DVCR LA token persist: $e');
    } finally {
      _flushInFlight = false;
    }
  }

  static Future<String> _installDocId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_installPref)?.trim() ?? '';
    if (_guestIdRe.hasMatch(existing)) return existing;
    final rand = Random.secure();
    final hex = List<int>.generate(16, (_) => rand.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    final id = 'g_$hex';
    await prefs.setString(_installPref, id);
    return id;
  }

  static Future<void> clear() async {
    if (kIsWeb || !Platform.isIOS) return;
    _pendingActivityId = null;
    _pendingActivityToken = null;
    _pendingMatchId = null;
    final user = FirebaseAuth.instance.currentUser;
    final guestId = await _installDocId();
    final ids = <String>{
      if (user != null) user.uid,
      guestId,
    };
    for (final id in ids) {
      try {
        await FirebaseFirestore.instance.collection(collection).doc(id).delete();
      } catch (e) {
        debugPrint('DVCR LA token clear: $e');
      }
    }
  }
}

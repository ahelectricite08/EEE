import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserPreferencesService extends ChangeNotifier {
  UserPreferencesService._();

  static final UserPreferencesService instance = UserPreferencesService._();

  static const _localFavoriteKey = 'dvcr_favorite_team';

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userDocSub;
  bool _initialized = false;
  String? _favoriteTeam;
  String? _uid;

  String? get favoriteTeam => _favoriteTeam;

  Future<void> init() async {
    if (_initialized) {
      return;
    }
    _initialized = true;
    await _loadLocalFavorite();
    FirebaseAuth.instance.authStateChanges().listen(_bindUser);
    await _bindUser(FirebaseAuth.instance.currentUser);
  }

  Future<void> _loadLocalFavorite() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final local = prefs.getString(_localFavoriteKey)?.trim();
      if (local != null && local.isNotEmpty) {
        _setFavoriteTeam(local);
      }
    } catch (_) {
      // Préférences indisponibles : on restera sur null jusqu’au profil.
    }
  }

  Future<void> _bindUser(User? user) async {
    await _userDocSub?.cancel();
    _userDocSub = null;
    _uid = user?.uid;

    if (user == null) {
      // Déconnecté : garder le choix local (Calendrier + Accueil).
      return;
    }

    _userDocSub = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .listen((snapshot) {
      final next = (snapshot.data()?['favoriteTeam'] as String?)?.trim();
      if (next == null || next.isEmpty) {
        // Profil vide : on conserve le local s’il existe.
        return;
      }
      _setFavoriteTeam(next);
      unawaited(_writeLocal(next));
    });
  }

  /// Persisté en local + sur le profil Firestore si connecté.
  Future<void> setFavoriteTeam(String? team) async {
    final next = team?.trim();
    final value = (next == null || next.isEmpty) ? null : next;
    _setFavoriteTeam(value);
    await _writeLocal(value);
    final uid = _uid ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set(
        {'favoriteTeam': value ?? FieldValue.delete()},
        SetOptions(merge: true),
      );
    } catch (_) {
      // Offline / permissions : le local suffit pour cette session.
    }
  }

  Future<void> _writeLocal(String? value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value == null) {
        await prefs.remove(_localFavoriteKey);
      } else {
        await prefs.setString(_localFavoriteKey, value);
      }
    } catch (_) {}
  }

  void _setFavoriteTeam(String? next) {
    if (_favoriteTeam == next) {
      return;
    }
    _favoriteTeam = next;
    // Reporter la notification évite les rebuilds pendant la fermeture d’un dialogue
    // (assertion `_dependencies.isEmpty` sur iPad lors du choix d’équipe favorite).
    SchedulerBinding.instance.addPostFrameCallback((_) {
      notifyListeners();
    });
  }
}

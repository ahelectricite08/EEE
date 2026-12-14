import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Carte score Android (notif ongoing custom). Le process tué est réveillé
/// par [DvcrLiveMessagingService] côté Kotlin — ce canal ne sert que
/// tant que le moteur Flutter tourne.
class LiveAndroidScoreCard {
  LiveAndroidScoreCard._();

  static const _channel = MethodChannel('fr.dvcr.app/live_score_card');

  static Future<bool> show(Map<String, dynamic> data) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('show', data);
      return ok == true;
    } catch (e) {
      debugPrint('DVCR Android score card: $e');
      return false;
    }
  }

  static Future<void> dismiss() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>('dismiss');
    } catch (e) {
      debugPrint('DVCR Android score card dismiss: $e');
    }
  }
}

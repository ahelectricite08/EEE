import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Mise en file `notifications_queue` — même chemin que l’écran admin Envoyer.
class ManualNotificationQueue {
  ManualNotificationQueue._();

  static const maxTitle = 100;
  static const maxBody = 360;

  /// Rappel match → topic club, ouvre la fiche match.
  static Future<DocumentReference<Map<String, dynamic>>> enqueueMatchReminder({
    required String matchId,
    required String title,
    required String body,
    String source = 'admin_envoyer',
  }) {
    return _enqueue(
      title: title,
      body: body,
      topic: 'dvcr_notifications',
      actionType: 'match_reminder',
      matchId: matchId,
      source: source,
    );
  }

  /// Événement calendrier → même topic / payload que le cron de début.
  static Future<DocumentReference<Map<String, dynamic>>> enqueueCalendarEvent({
    required String eventId,
    required String title,
    required String body,
    String? url,
    String source = 'admin_envoyer',
  }) {
    return _enqueue(
      title: title,
      body: body,
      topic: 'dvcr_live',
      actionType: 'calendar_event',
      eventId: eventId,
      url: url,
      source: source,
    );
  }

  static Future<DocumentReference<Map<String, dynamic>>> _enqueue({
    required String title,
    required String body,
    required String topic,
    required String actionType,
    required String source,
    String matchId = '',
    String eventId = '',
    String? url,
  }) async {
    final t = title.trim();
    final b = body.trim();
    if (t.isEmpty || b.isEmpty) {
      throw StateError('Titre et message requis.');
    }
    if (t.length > maxTitle || b.length > maxBody) {
      throw StateError(
        'Texte trop long (titre ≤ $maxTitle, message ≤ $maxBody).',
      );
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final payload = <String, dynamic>{
      'title': t,
      'body': b,
      'topic': topic,
      'createdAt': FieldValue.serverTimestamp(),
      'sentAt': FieldValue.serverTimestamp(),
      'status': 'pending',
      'actionType': actionType,
      'articleId': '',
      'matchId': matchId.trim(),
      'eventId': eventId.trim(),
      'targetPlatform': 'all',
      'targetAudience': 'all',
      'source': source,
      'createdBy': uid,
    };
    final link = (url ?? '').trim();
    if (link.isNotEmpty) payload['url'] = link;

    return FirebaseFirestore.instance.collection('notifications_queue').add(payload);
  }
}

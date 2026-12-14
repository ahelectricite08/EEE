import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../constants/club_branding.dart';
import '../constants/notification_channels.dart';

enum MatchReminderMode {
  dayBefore,
  fourHoursBefore,
  hourBefore;

  String get key {
    switch (this) {
      case MatchReminderMode.dayBefore:
        return '24h';
      case MatchReminderMode.fourHoursBefore:
        return '4h';
      case MatchReminderMode.hourBefore:
        return '1h';
    }
  }

  String get label {
    switch (this) {
      case MatchReminderMode.dayBefore:
        return '24h avant';
      case MatchReminderMode.fourHoursBefore:
        return '4h avant';
      case MatchReminderMode.hourBefore:
        return '1h avant';
    }
  }

  Duration get offset {
    switch (this) {
      case MatchReminderMode.dayBefore:
        return const Duration(hours: 24);
      case MatchReminderMode.fourHoursBefore:
        return const Duration(hours: 4);
      case MatchReminderMode.hourBefore:
        return const Duration(hours: 1);
    }
  }

  /// Heure du rappel : [offset] avant le coup d’envoi ; si c’est déjà passé,
  /// au coup d’envoi ; `null` une fois le match commencé (rien à programmer).
  DateTime? fireAt(DateTime kickoff, {required DateTime now}) {
    final preferred = kickoff.subtract(offset);
    if (preferred.isAfter(now)) return preferred;
    if (kickoff.isAfter(now.add(const Duration(minutes: 1)))) return kickoff;
    return null;
  }

  /// Sous-titre de la ligne « Me rappeler » pour un rappel à [fireAt].
  String reminderSubtitle(DateTime kickoff, DateTime fireAt) =>
      fireAt.isBefore(kickoff)
          ? 'Notification $label le coup d’envoi'
          : 'Notification au coup d’envoi';

  static MatchReminderMode fromKey(String? value) {
    switch (value) {
      case '24h':
        return MatchReminderMode.dayBefore;
      case '4h':
        return MatchReminderMode.fourHoursBefore;
      case '1h':
        return MatchReminderMode.hourBefore;
      case 'kickoff':
        // Le coup d’envoi part déjà en push live — plus un choix de rappel.
        return MatchReminderMode.hourBefore;
      default:
        return MatchReminderMode.hourBefore;
    }
  }
}

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static FlutterLocalNotificationsPlugin get plugin => _plugin;
  static bool _initialized = false;
  static void Function(String?)? _tapHandler;

  static const AndroidNotificationChannel _liveChannel =
      AndroidNotificationChannel(
        DvcrNotificationChannels.live,
        'Live ${ClubBranding.shortName}',
        description:
            'Match en direct du ${ClubBranding.displayName} (coup d\'envoi, mi-temps, fin)',
        importance: Importance.high,
      );
  static const AndroidNotificationChannel _alertsChannel =
      AndroidNotificationChannel(
        DvcrNotificationChannels.alerts,
        'DVCR Alertes',
        description: 'Alertes générales DVCR',
        importance: Importance.high,
      );
  static const AndroidNotificationChannel _articlesChannel =
      AndroidNotificationChannel(
        DvcrNotificationChannels.articles,
        'DVCR Actus',
        description: 'Notifications des articles DVCR',
        importance: Importance.high,
      );
  static const AndroidNotificationChannel _liveEventsChannel =
      AndroidNotificationChannel(
        DvcrNotificationChannels.liveEvents,
        'Match ${ClubBranding.shortName} — temps forts',
        description:
            'Buts, cartons et faits de jeu du ${ClubBranding.displayName}',
        importance: Importance.high,
      );
  static const AndroidNotificationChannel _notificationsChannel =
      AndroidNotificationChannel(
        DvcrNotificationChannels.reminders,
        'DVCR Rappels',
        description: 'Rappels de match et notifications importantes',
        importance: Importance.high,
      );
  static const AndroidNotificationChannel _matchReminderChannel =
      AndroidNotificationChannel(
        DvcrNotificationChannels.matchReminder,
        'Rappels de match',
        description: 'Notifications pour chaque match favori',
        importance: Importance.high,
      );
  static const AndroidNotificationChannel _liveStickyScoreChannel =
      AndroidNotificationChannel(
        DvcrNotificationChannels.liveStickyScore,
        'Score live (écran de verrouillage)',
        description:
            'Score affiché en permanence sur l’écran de verrouillage pendant le direct',
        importance: Importance.high,
      );

  static void setNotificationTapHandler(void Function(String?) handler) {
    _tapHandler = handler;
  }

  static Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();

    const android = AndroidInitializationSettings('@drawable/ic_launcher_foreground');
    // iOS : ne pas demander alert/badge/son ici — ça ouvre la popup Apple
    // au boot. La demande passe par [FcmTokenService.requestPermissionIfNotDetermined].
    final ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
      notificationCategories: DvcrNotificationChannels.darwinCategories,
    );
    await _plugin.initialize(
      InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        _tapHandler?.call(response.payload);
      },
    );

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    // Ne pas demander POST_NOTIFICATIONS / alarmes exactes ici : sur Android 12+
    // `requestExactAlarmsPermission` ouvre l’écran Paramètres et bloque le
    // cold start (ANR / plantages Play). Les canaux suffisent au boot.
    await androidPlugin?.createNotificationChannel(_liveChannel);
    await androidPlugin?.createNotificationChannel(_alertsChannel);
    await androidPlugin?.createNotificationChannel(_articlesChannel);
    await androidPlugin?.createNotificationChannel(_liveEventsChannel);
    await androidPlugin?.createNotificationChannel(_notificationsChannel);
    await androidPlugin?.createNotificationChannel(_matchReminderChannel);
    await androidPlugin?.createNotificationChannel(_liveStickyScoreChannel);

    _initialized = true;
  }

  /// FCM live = sync silencieux ; push visible si notifyVisible ou sans LA.
  static bool shouldDisplayBanner(RemoteMessage message) {
    final data = message.data;
    if (data['syncLiveActivity'] == '1' && data['notifyVisible'] != '1') {
      return false;
    }
    if (data['endLive'] == '1' || data['type'] == 'live_end') {
      return data['notifyVisible'] == '1' || message.notification != null;
    }
    if (data['type'] == 'live_sync') return false;
    return message.notification != null;
  }

  /// Push locale quand pas de Live Activity active (FCM silencieux + alertTitle).
  /// Push locale unique (même id + tag Android) — un but ne doit pas empiler 3 notifs.
  static const liveEventNotificationId = 8802;
  static const liveAndroidTag = 'dvcr_live';

  static String? _liveDedupeKey;
  static DateTime? _liveDedupeAt;

  static void resetLiveDedupeForTest() {
    _liveDedupeKey = null;
    _liveDedupeAt = null;
  }

  static bool isLiveHeadsUpType(String type) {
    if (type.isEmpty) return false;
    final channel = DvcrNotificationChannels.fromMessageType(type);
    return channel == DvcrNotificationChannels.live ||
        channel == DvcrNotificationChannels.liveEvents;
  }

  static bool consumeLiveBannerDedupe(String key) {
    final now = DateTime.now();
    if (_liveDedupeKey == key &&
        _liveDedupeAt != null &&
        now.difference(_liveDedupeAt!) < const Duration(seconds: 8)) {
      return true;
    }
    _liveDedupeKey = key;
    _liveDedupeAt = now;
    return false;
  }

  static Future<void> showLiveEvent({
    required String title,
    required String body,
    required String type,
  }) async {
    final key = '$type|$title|$body';
    if (consumeLiveBannerDedupe(key)) return;
    await init();
    final channelId = DvcrNotificationChannels.fromMessageType(
      type.isEmpty ? 'live_start' : type,
    );

    await _plugin.show(
      liveEventNotificationId,
      title,
      body.isEmpty ? title : body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          DvcrNotificationChannels.displayName(channelId),
          channelDescription: DvcrNotificationChannels.description(channelId),
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_launcher_foreground',
          onlyAlertOnce: true,
          tag: liveAndroidTag,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          threadIdentifier: channelId,
          categoryIdentifier: channelId,
        ),
      ),
      payload: jsonEncode({'type': type}),
    );
  }

  static Future<void> showRemoteMessage(RemoteMessage message) async {
    if (!shouldDisplayBanner(message)) return;
    await init();

    final remoteNotification = message.notification;
    final data = Map<String, dynamic>.from(message.data);
    final title =
        remoteNotification?.title ?? data['title']?.toString() ?? 'DVCR';
    final body = remoteNotification?.body ?? data['body']?.toString() ?? '';
    final type = data['type']?.toString() ?? '';
    final liveHeadsUp = isLiveHeadsUpType(type);
    if (liveHeadsUp &&
        consumeLiveBannerDedupe('$type|$title|$body')) {
      return;
    }
    final channelId = _channelIdForMessage(message);

    await _plugin.show(
      liveHeadsUp
          ? liveEventNotificationId
          : DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          DvcrNotificationChannels.displayName(channelId),
          channelDescription: DvcrNotificationChannels.description(channelId),
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_launcher_foreground',
          onlyAlertOnce: liveHeadsUp,
          tag: liveHeadsUp ? liveAndroidTag : null,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          threadIdentifier: channelId,
          categoryIdentifier: channelId,
        ),
      ),
      payload: jsonEncode(data),
    );
  }

  static Future<void> scheduleMatchReminder({
    required String matchId,
    required String team1,
    required String team2,
    required DateTime matchDate,
    MatchReminderMode mode = MatchReminderMode.hourBefore,
  }) async {
    await init();

    final reminderTime = mode.fireAt(matchDate, now: DateTime.now());
    if (reminderTime == null) return;
    final atKickoff = !reminderTime.isBefore(matchDate);

    const channelId = DvcrNotificationChannels.matchReminder;

    await _plugin.zonedSchedule(
      _notificationId(matchId, mode),
      atKickoff ? 'Coup d’envoi !' : 'Match ${mode.label.toLowerCase()}',
      '$team1 vs $team2',
      tz.TZDateTime.from(reminderTime, tz.local),
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          DvcrNotificationChannels.displayName(channelId),
          channelDescription: DvcrNotificationChannels.description(channelId),
          importance: Importance.high,
          priority: Priority.high,
          icon: '@drawable/ic_launcher_foreground',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
          threadIdentifier: channelId,
          categoryIdentifier: channelId,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: jsonEncode({
        'type': 'match_reminder',
        'matchId': matchId,
      }),
    );
  }

  static Future<void> cancelMatchReminder(String matchId) async {
    await init();
    for (final mode in MatchReminderMode.values) {
      await _plugin.cancel(_notificationId(matchId, mode));
    }
    await _plugin.cancel(_idFor(matchId, 'kickoff'));
  }

  static int _notificationId(String matchId, MatchReminderMode mode) {
    return _idFor(matchId, mode.key);
  }

  static int _idFor(String matchId, String modeKey) {
    return '${matchId}_$modeKey'.hashCode.abs() % 100000;
  }

  static String _channelIdForMessage(RemoteMessage message) {
    final androidChannelId = message.notification?.android?.channelId;
    if (androidChannelId != null && androidChannelId.isNotEmpty) {
      return androidChannelId;
    }

    return DvcrNotificationChannels.fromMessageType(
      message.data['type']?.toString(),
    );
  }
}

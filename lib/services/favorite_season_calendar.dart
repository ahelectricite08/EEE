import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../features/home/domain/home_affiche.dart';
import '../models/match_model.dart';
import '../screens/matches/matches_helpers.dart';
import '../utils/match_competition.dart';
import '../utils/match_device_calendar.dart';

/// L’événement commence 30 min avant le coup d’envoi (avant-match DVCR).
const seasonCalendarLead = Duration(minutes: 30);

/// Fin = coup d’envoi + 2 h (même durée qu’un match seul, départ décalé).
const seasonCalendarTail = Duration(hours: 2);

/// Clé stable : Sedan / CSSA partagent le même calendrier synchronisé.
String seasonCalendarTeamKey(String team) {
  if (isSedanTeam(team)) return 'sedan';
  return normalizeTeamLabel(team);
}

/// Réserve / R2 : hors saison favorite (équipe première, coupes comprises).
bool seasonCalendarSkipsReserve(MatchModel match) =>
    MatchCompetition.isReserveOrR2(match.competition, matchId: match.id);

/// Titre : « Avant-match DVCR · Sedan – Épernay ». L’heure reste dans les notes.
String seasonCalendarTitle(MatchModel match) {
  String label(String team) => isSedanTeam(team) ? 'Sedan' : team.trim();
  return 'Avant-match DVCR · ${label(match.team1)} – ${label(match.team2)}';
}

/// Lien YouTube réel uniquement. Pas de deep link inventé.
Uri? seasonCalendarYoutube(MatchModel match) {
  final raw = match.youtubeUrl?.trim() ?? '';
  if (raw.isEmpty) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return null;
  }
  if (uri.host.isEmpty) return null;
  return uri;
}

/// Notes : heure réelle du coup d’envoi, stade, YouTube s’il existe.
String seasonCalendarNotes(MatchModel match) {
  final kick = homeKickoffHour(match.date);
  final loc = MatchDeviceCalendar.eventLocation(match);
  final comp = match.competition.trim();
  final yt = seasonCalendarYoutube(match);
  return [
    'Coup d’envoi à $kick.',
    'Avant-match DVCR.',
    if (comp.isNotEmpty) comp,
    if (loc != null) loc,
    if (yt != null) 'YouTube : $yt',
    'Ouvre l’app DVCR pour suivre le match.',
    'Réf. ${MatchDeviceCalendar.eventUid(match)}',
  ].join('\n');
}

/// Null si l’heure est inconnue (minuit) : on n’invente pas de coup d’envoi.
SeasonCalendarDraft? seasonCalendarDraft(MatchModel match) {
  if (!MatchDeviceCalendar.hasKnownKickoff(match.date)) return null;
  final start = match.date.subtract(seasonCalendarLead);
  final end = match.date.add(seasonCalendarTail);
  final location = MatchDeviceCalendar.eventLocation(match);
  final url = seasonCalendarYoutube(match)?.toString();
  return SeasonCalendarDraft(
    matchId: match.id,
    title: seasonCalendarTitle(match),
    notes: seasonCalendarNotes(match),
    location: location,
    url: url,
    start: start,
    end: end,
  );
}

class SeasonCalendarDraft {
  const SeasonCalendarDraft({
    required this.matchId,
    required this.title,
    required this.notes,
    required this.start,
    required this.end,
    this.location,
    this.url,
  });

  final String matchId;
  final String title;
  final String notes;
  final String? location;
  final String? url;
  final DateTime start;
  final DateTime end;

  String get fingerprint {
    final loc = location ?? '';
    final link = url ?? '';
    return '${start.toUtc().toIso8601String()}|'
        '${end.toUtc().toIso8601String()}|'
        '$title|$loc|$link|$notes';
  }
}

class StoredSeasonEvent {
  const StoredSeasonEvent({
    required this.matchId,
    required this.eventId,
    required this.fingerprint,
    required this.start,
  });

  final String matchId;
  final String eventId;
  final String fingerprint;
  final DateTime start;

  Map<String, dynamic> toJson() => {
        'matchId': matchId,
        'eventId': eventId,
        'fingerprint': fingerprint,
        'start': start.toUtc().toIso8601String(),
      };

  static StoredSeasonEvent? fromJson(Map<String, dynamic> json) {
    final matchId = json['matchId']?.toString() ?? '';
    final eventId = json['eventId']?.toString() ?? '';
    final fingerprint = json['fingerprint']?.toString() ?? '';
    final start = DateTime.tryParse(json['start']?.toString() ?? '');
    if (matchId.isEmpty || eventId.isEmpty || start == null) return null;
    return StoredSeasonEvent(
      matchId: matchId,
      eventId: eventId,
      fingerprint: fingerprint,
      start: start.toUtc(),
    );
  }
}

class SeasonCalendarSyncSnapshot {
  const SeasonCalendarSyncSnapshot({
    this.calendarId,
    this.teams = const {},
  });

  static const empty = SeasonCalendarSyncSnapshot();

  final String? calendarId;

  /// Clé équipe → matchId → événement déjà écrit.
  final Map<String, Map<String, StoredSeasonEvent>> teams;

  Map<String, StoredSeasonEvent> eventsFor(String team) =>
      teams[seasonCalendarTeamKey(team)] ?? const {};

  bool hasEventsFor(String team) => eventsFor(team).isNotEmpty;

  SeasonCalendarSyncSnapshot copyWith({
    String? calendarId,
    Map<String, Map<String, StoredSeasonEvent>>? teams,
  }) {
    return SeasonCalendarSyncSnapshot(
      calendarId: calendarId ?? this.calendarId,
      teams: teams ?? this.teams,
    );
  }

  Map<String, dynamic> toJson() => {
        'calendarId': calendarId,
        'teams': {
          for (final team in teams.entries)
            team.key: {
              for (final event in team.value.entries)
                event.key: event.value.toJson(),
            },
        },
      };

  static SeasonCalendarSyncSnapshot fromJson(Map<String, dynamic> json) {
    final teamsRaw = json['teams'];
    final teams = <String, Map<String, StoredSeasonEvent>>{};
    if (teamsRaw is Map) {
      for (final entry in teamsRaw.entries) {
        final bucket = <String, StoredSeasonEvent>{};
        final rawBucket = entry.value;
        if (rawBucket is Map) {
          for (final event in rawBucket.entries) {
            final value = event.value;
            if (value is! Map) continue;
            final stored = StoredSeasonEvent.fromJson(
              Map<String, dynamic>.from(value),
            );
            if (stored == null) continue;
            bucket[stored.matchId] = stored;
          }
        }
        if (bucket.isNotEmpty) teams[entry.key.toString()] = bucket;
      }
    }
    final id = json['calendarId']?.toString();
    return SeasonCalendarSyncSnapshot(
      calendarId: (id == null || id.isEmpty) ? null : id,
      teams: teams,
    );
  }
}

/// Calendrier modifiable du téléphone (défaut, sinon le premier accessible).
class SeasonCalendarChoice {
  const SeasonCalendarChoice({
    required this.id,
    this.isDefault = false,
    this.readOnly = false,
  });

  final String id;
  final bool isDefault;
  final bool readOnly;
}

String? pickSeasonCalendarId(
  Iterable<SeasonCalendarChoice> calendars,
  String? preferredId,
) {
  final writable = [
    for (final c in calendars)
      if (!c.readOnly && c.id.trim().isNotEmpty) c,
  ];
  if (writable.isEmpty) return null;
  final preferred = preferredId?.trim();
  if (preferred != null && preferred.isNotEmpty) {
    for (final c in writable) {
      if (c.id == preferred) return c.id;
    }
  }
  for (final c in writable) {
    if (c.isDefault) return c.id;
  }
  return writable.first.id;
}

class SeasonSyncPlan {
  const SeasonSyncPlan({
    required this.toCreate,
    required this.toUpdate,
    required this.toRemove,
    required this.unchanged,
  });

  final List<SeasonCalendarDraft> toCreate;
  final List<({SeasonCalendarDraft draft, StoredSeasonEvent previous})>
      toUpdate;
  final List<StoredSeasonEvent> toRemove;
  final List<StoredSeasonEvent> unchanged;
}

/// Créer les nouveaux, mettre à jour si l’horaire a changé, retirer les
/// matchs à venir disparus. Les événements déjà passés restent.
SeasonSyncPlan planSeasonSync({
  required List<SeasonCalendarDraft> desired,
  required Map<String, StoredSeasonEvent> stored,
  required DateTime now,
}) {
  final wanted = <String>{};
  final toCreate = <SeasonCalendarDraft>[];
  final toUpdate =
      <({SeasonCalendarDraft draft, StoredSeasonEvent previous})>[];
  final unchanged = <StoredSeasonEvent>[];
  for (final draft in desired) {
    if (!wanted.add(draft.matchId)) continue;
    final prev = stored[draft.matchId];
    if (prev == null) {
      toCreate.add(draft);
    } else if (prev.fingerprint == draft.fingerprint) {
      unchanged.add(prev);
    } else {
      toUpdate.add((draft: draft, previous: prev));
    }
  }
  final toRemove = <StoredSeasonEvent>[];
  for (final prev in stored.values) {
    if (wanted.contains(prev.matchId)) continue;
    if (prev.start.isAfter(now)) {
      toRemove.add(prev);
    } else {
      unchanged.add(prev);
    }
  }
  return SeasonSyncPlan(
    toCreate: toCreate,
    toUpdate: toUpdate,
    toRemove: toRemove,
    unchanged: unchanged,
  );
}

enum SeasonCalendarAccess { granted, denied, unsupported }

abstract class SeasonCalendarGateway {
  Future<SeasonCalendarAccess> ensureAccess();
  Future<String?> resolveCalendarId(String? preferredId);
  Future<String?> createEvent(String calendarId, SeasonCalendarDraft draft);
  Future<bool> updateEvent(
    String calendarId,
    String eventId,
    SeasonCalendarDraft draft,
  );
  Future<bool> deleteEvent(String calendarId, String eventId);
}

abstract class SeasonCalendarSyncStore {
  Future<SeasonCalendarSyncSnapshot> read();
  Future<void> write(SeasonCalendarSyncSnapshot snapshot);
}

class SeasonCalendarPrefsStore implements SeasonCalendarSyncStore {
  static const key = 'dvcr_season_calendar_sync_v1';

  @override
  Future<SeasonCalendarSyncSnapshot> read() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return SeasonCalendarSyncSnapshot.empty;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return SeasonCalendarSyncSnapshot.empty;
      return SeasonCalendarSyncSnapshot.fromJson(
        Map<String, dynamic>.from(decoded),
      );
    } catch (_) {
      return SeasonCalendarSyncSnapshot.empty;
    }
  }

  @override
  Future<void> write(SeasonCalendarSyncSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(snapshot.toJson()));
  }
}

class MemorySeasonCalendarSyncStore implements SeasonCalendarSyncStore {
  SeasonCalendarSyncSnapshot snapshot = SeasonCalendarSyncSnapshot.empty;

  @override
  Future<SeasonCalendarSyncSnapshot> read() async => snapshot;

  @override
  Future<void> write(SeasonCalendarSyncSnapshot next) async {
    snapshot = next;
  }
}

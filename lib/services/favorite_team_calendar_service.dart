import 'package:flutter/foundation.dart';

import '../models/fff_season_config.dart';
import '../models/match_model.dart';
import '../screens/matches/matches_helpers.dart';
import '../utils/match_device_calendar.dart';
import 'device_season_calendar_gateway.dart';
import 'favorite_season_calendar.dart';
import 'match_service.dart';
import 'user_preferences_service.dart';

enum FavoriteTeamCalendarStatus {
  webUnsupported,
  noFavoriteTeam,
  noUpcomingMatches,
  kickoffUnknown,
  permissionDenied,
  noWritableCalendar,
  synced,
  failed,
}

class FavoriteTeamCalendarOutcome {
  const FavoriteTeamCalendarOutcome({
    required this.status,
    this.added = 0,
    this.updated = 0,
    this.removed = 0,
    this.alreadySynced = false,
    this.incomplete = false,
    this.teamName,
  });

  final FavoriteTeamCalendarStatus status;
  final int added;
  final int updated;
  final int removed;
  final bool alreadySynced;
  final bool incomplete;
  final String? teamName;

  int get count => added;
}

/// Matchs à venir de l’équipe favorite → calendrier du téléphone.
/// Début = coup d’envoi − 30 min. « Mettre à jour » réécrit l’horaire,
/// ajoute les nouveaux matchs et retire ceux annulés, sans doublon.
abstract final class FavoriteTeamCalendarService {
  FavoriteTeamCalendarService._();

  static String? normalizedFavoriteTeam(String? raw) {
    final t = raw?.trim();
    if (t == null || t.isEmpty) return null;
    return t;
  }

  static String currentSeasonLabel([DateTime? now]) =>
      FffSeasonConfig.frenchFootballSeasonLabel(now);

  static DateTime seasonStart(String seasonLabel) {
    final years = FffSeasonConfig.parseSeasonYears(seasonLabel);
    if (years == null) {
      final y = DateTime.now().year;
      return DateTime(y, 7, 1);
    }
    return DateTime(years.$1, 7, 1);
  }

  static DateTime seasonEndExclusive(String seasonLabel) {
    final years = FffSeasonConfig.parseSeasonYears(seasonLabel);
    if (years == null) {
      return DateTime(DateTime.now().year + 1, 7, 1);
    }
    return DateTime(years.$2, 7, 1);
  }

  /// Bornage requête : aujourd’hui → fin de saison (pas l’historique).
  static DateTime fetchStart({
    DateTime? now,
    required String seasonLabel,
  }) {
    final t = now ?? DateTime.now();
    final today = DateTime(t.year, t.month, t.day);
    final start = seasonStart(seasonLabel);
    return today.isAfter(start) ? today : start;
  }

  static bool belongsToSeason(MatchModel match, String seasonLabel) {
    if (FffSeasonConfig.dateInSeason(match.date, seasonLabel)) return true;
    final fs = match.fffSeason?.trim();
    return fs != null && fs.isNotEmpty && fs == seasonLabel;
  }

  static bool isStillToPlay(MatchModel match, DateTime now) {
    if (match.status == MatchStatus.finished) return false;
    if (match.status == MatchStatus.live) return false;
    final matchDay = DateTime(match.date.year, match.date.month, match.date.day);
    final today = DateTime(now.year, now.month, now.day);
    if (matchDay.isBefore(today)) return false;
    if (MatchDeviceCalendar.hasKnownKickoff(match.date) &&
        match.date.isBefore(now)) {
      return false;
    }
    return true;
  }

  static List<MatchModel> selectExportable({
    required Iterable<MatchModel> matches,
    required String favoriteTeam,
    required String seasonLabel,
    DateTime? now,
  }) {
    final team = normalizedFavoriteTeam(favoriteTeam);
    if (team == null) return const [];
    final t = now ?? DateTime.now();
    final out = matches.where((m) {
      if (!matchIncludesPreferredTeam(m, team)) return false;
      if (seasonCalendarSkipsReserve(m)) return false;
      if (!belongsToSeason(m, seasonLabel)) return false;
      return isStillToPlay(m, t);
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  static String emptyMessage(String team) =>
      'Aucun match à venir pour $team cette saison.';

  static String userMessage(FavoriteTeamCalendarOutcome outcome) {
    final team = outcome.teamName ?? 'ton équipe';
    switch (outcome.status) {
      case FavoriteTeamCalendarStatus.webUnsupported:
        return 'Le calendrier du téléphone n’est pas dispo sur le web.';
      case FavoriteTeamCalendarStatus.noFavoriteTeam:
        return 'Choisis d’abord ton équipe favorite.';
      case FavoriteTeamCalendarStatus.noUpcomingMatches:
        return emptyMessage(team);
      case FavoriteTeamCalendarStatus.kickoffUnknown:
        return 'Les coups d’envoi de $team ne sont pas encore annoncés.';
      case FavoriteTeamCalendarStatus.permissionDenied:
        return 'Accès au calendrier refusé.';
      case FavoriteTeamCalendarStatus.noWritableCalendar:
        return 'Aucun calendrier modifiable sur ce téléphone.';
      case FavoriteTeamCalendarStatus.failed:
        return 'Impossible d’ajouter au calendrier.';
      case FavoriteTeamCalendarStatus.synced:
        final text = _syncedMessage(outcome);
        if (!outcome.incomplete) return text;
        return '$text Certains matchs n’ont pas pu être écrits.';
    }
  }

  static String _syncedMessage(FavoriteTeamCalendarOutcome outcome) {
    if (outcome.added == 0 && outcome.updated == 0 && outcome.removed == 0) {
      return 'Calendrier déjà à jour.';
    }
    final bits = <String>[
      if (outcome.added > 0)
        outcome.added <= 1
            ? '${outcome.added} match ajouté'
            : '${outcome.added} matchs ajoutés',
      if (outcome.updated > 0)
        outcome.updated <= 1
            ? '${outcome.updated} horaire modifié'
            : '${outcome.updated} horaires modifiés',
      if (outcome.removed > 0)
        outcome.removed <= 1
            ? '${outcome.removed} match retiré'
            : '${outcome.removed} matchs retirés',
    ];
    final head = outcome.alreadySynced
        ? 'Calendrier mis à jour'
        : 'Saison ajoutée au calendrier';
    return '$head : ${bits.join(', ')}.';
  }

  /// Demande tout de suite l’autorisation calendrier du téléphone.
  static Future<SeasonCalendarAccess> requestAccess({
    SeasonCalendarGateway? gateway,
  }) async {
    if (kIsWeb) return SeasonCalendarAccess.unsupported;
    try {
      return await (gateway ?? DeviceSeasonCalendarGateway()).ensureAccess();
    } catch (_) {
      return SeasonCalendarAccess.denied;
    }
  }

  static Future<bool> hasSynced(
    String team, {
    SeasonCalendarSyncStore? store,
  }) async {
    final snap = await (store ?? SeasonCalendarPrefsStore()).read();
    return snap.hasEventsFor(team);
  }

  /// Message sous le CTA quand le téléphone n’est plus aligné avec les matchs.
  static const changedAttentionMessage =
      'Attention : le calendrier a changé — mets-le à jour.';

  /// `true` si une saison est déjà sur le téléphone et que matchs / horaires
  /// distants diffèrent du dernier sync (à créer, modifier ou retirer).
  static Future<bool> needsDeviceUpdate({
    String? favoriteTeam,
    DateTime? now,
    SeasonCalendarSyncStore? store,
    Future<List<MatchModel>> Function(DateTime start, DateTime end)?
        loadMatches,
  }) async {
    if (kIsWeb) return false;

    final team = normalizedFavoriteTeam(
      favoriteTeam ?? UserPreferencesService.instance.favoriteTeam,
    );
    if (team == null) return false;

    final memory = store ?? SeasonCalendarPrefsStore();
    final previous = await memory.read();
    final stored = previous.eventsFor(team);
    if (stored.isEmpty) return false;

    final t = now ?? DateTime.now();
    final season = currentSeasonLabel(t);
    final start = fetchStart(now: t, seasonLabel: season);
    final end = seasonEndExclusive(season);
    final reader = loadMatches ??
        (DateTime from, DateTime to) => MatchService.fetchInDateRange(
              startInclusive: from,
              endExclusive: to,
            );

    List<MatchModel> all;
    try {
      all = await reader(start, end);
    } catch (_) {
      return false;
    }

    final selected = selectExportable(
      matches: all,
      favoriteTeam: team,
      seasonLabel: season,
      now: t,
    );
    // Même règle que sync : horaires TBA → pas d’alarme « mets à jour ».
    if (selected.isNotEmpty) {
      final known =
          selected.any((m) => MatchDeviceCalendar.hasKnownKickoff(m.date));
      if (!known) return false;
    }

    final drafts = <SeasonCalendarDraft>[
      for (final match in selected)
        if (seasonCalendarDraft(match) case final draft?) draft,
    ];
    final plan = planSeasonSync(desired: drafts, stored: stored, now: t);
    return plan.toCreate.isNotEmpty ||
        plan.toUpdate.isNotEmpty ||
        plan.toRemove.isNotEmpty;
  }

  static Future<FavoriteTeamCalendarOutcome> syncToDevice({
    String? favoriteTeam,
    DateTime? now,
    SeasonCalendarGateway? gateway,
    SeasonCalendarSyncStore? store,
    Future<List<MatchModel>> Function(DateTime start, DateTime end)?
        loadMatches,
  }) async {
    if (kIsWeb) {
      return const FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.webUnsupported,
      );
    }

    final team = normalizedFavoriteTeam(
      favoriteTeam ?? UserPreferencesService.instance.favoriteTeam,
    );
    if (team == null) {
      return const FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.noFavoriteTeam,
      );
    }

    final t = now ?? DateTime.now();
    final season = currentSeasonLabel(t);
    final start = fetchStart(now: t, seasonLabel: season);
    final end = seasonEndExclusive(season);
    final reader = loadMatches ??
        (DateTime from, DateTime to) => MatchService.fetchInDateRange(
              startInclusive: from,
              endExclusive: to,
            );

    List<MatchModel> all;
    try {
      all = await reader(start, end);
    } catch (_) {
      return FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.failed,
        teamName: team,
      );
    }

    final selected = selectExportable(
      matches: all,
      favoriteTeam: team,
      seasonLabel: season,
      now: t,
    );
    if (selected.isEmpty) {
      return FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.noUpcomingMatches,
        teamName: team,
      );
    }
    final drafts = <SeasonCalendarDraft>[
      for (final match in selected)
        if (seasonCalendarDraft(match) case final draft?) draft,
    ];
    if (drafts.isEmpty) {
      return FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.kickoffUnknown,
        teamName: team,
      );
    }

    final cal = gateway ?? DeviceSeasonCalendarGateway();
    final memory = store ?? SeasonCalendarPrefsStore();
    SeasonCalendarAccess access;
    try {
      access = await cal.ensureAccess();
    } catch (_) {
      return FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.failed,
        teamName: team,
      );
    }
    switch (access) {
      case SeasonCalendarAccess.unsupported:
        return FavoriteTeamCalendarOutcome(
          status: FavoriteTeamCalendarStatus.webUnsupported,
          teamName: team,
        );
      case SeasonCalendarAccess.denied:
        return FavoriteTeamCalendarOutcome(
          status: FavoriteTeamCalendarStatus.permissionDenied,
          teamName: team,
        );
      case SeasonCalendarAccess.granted:
        break;
    }

    final previous = await memory.read();
    String? calendarId;
    try {
      calendarId = await cal.resolveCalendarId(previous.calendarId);
    } catch (_) {
      return FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.failed,
        teamName: team,
      );
    }
    if (calendarId == null) {
      return FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.noWritableCalendar,
        teamName: team,
      );
    }

    final calendarChanged =
        previous.calendarId != null && previous.calendarId != calendarId;
    final stored = calendarChanged ? const <String, StoredSeasonEvent>{} : previous.eventsFor(team);
    final alreadySynced = stored.isNotEmpty;
    final plan = planSeasonSync(desired: drafts, stored: stored, now: t);

    var added = 0;
    var updated = 0;
    var removed = 0;
    var failures = 0;
    final next = <String, StoredSeasonEvent>{
      for (final event in plan.unchanged) event.matchId: event,
    };

    for (final draft in plan.toCreate) {
      final id = await _tryCreate(cal, calendarId, draft);
      if (id == null) {
        failures++;
        continue;
      }
      next[draft.matchId] = _stored(draft, id);
      added++;
    }
    for (final item in plan.toUpdate) {
      final ok = await _tryUpdate(
        cal,
        calendarId,
        item.previous.eventId,
        item.draft,
      );
      if (ok) {
        next[item.draft.matchId] = _stored(item.draft, item.previous.eventId);
        updated++;
        continue;
      }
      final id = await _tryCreate(cal, calendarId, item.draft);
      if (id == null) {
        failures++;
        next[item.draft.matchId] = item.previous;
        continue;
      }
      next[item.draft.matchId] = _stored(item.draft, id);
      added++;
    }
    for (final event in plan.toRemove) {
      final ok = await _tryDelete(cal, calendarId, event.eventId);
      if (ok) {
        removed++;
      } else {
        failures++;
        next[event.matchId] = event;
      }
    }

    if (added == 0 && updated == 0 && removed == 0 && failures > 0) {
      return FavoriteTeamCalendarOutcome(
        status: FavoriteTeamCalendarStatus.failed,
        teamName: team,
      );
    }

    final teams = Map<String, Map<String, StoredSeasonEvent>>.from(
      previous.teams,
    );
    teams[seasonCalendarTeamKey(team)] = next;
    await memory.write(
      previous.copyWith(calendarId: calendarId, teams: teams),
    );

    return FavoriteTeamCalendarOutcome(
      status: FavoriteTeamCalendarStatus.synced,
      added: added,
      updated: updated,
      removed: removed,
      alreadySynced: alreadySynced,
      incomplete: failures > 0,
      teamName: team,
    );
  }

  static StoredSeasonEvent _stored(SeasonCalendarDraft draft, String eventId) {
    return StoredSeasonEvent(
      matchId: draft.matchId,
      eventId: eventId,
      fingerprint: draft.fingerprint,
      start: draft.start.toUtc(),
    );
  }

  static Future<String?> _tryCreate(
    SeasonCalendarGateway gateway,
    String calendarId,
    SeasonCalendarDraft draft,
  ) async {
    try {
      return await gateway.createEvent(calendarId, draft);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> _tryUpdate(
    SeasonCalendarGateway gateway,
    String calendarId,
    String eventId,
    SeasonCalendarDraft draft,
  ) async {
    try {
      return await gateway.updateEvent(calendarId, eventId, draft);
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _tryDelete(
    SeasonCalendarGateway gateway,
    String calendarId,
    String eventId,
  ) async {
    try {
      return await gateway.deleteEvent(calendarId, eventId);
    } catch (_) {
      return false;
    }
  }
}

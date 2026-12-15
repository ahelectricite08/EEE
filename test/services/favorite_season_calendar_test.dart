import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/services/favorite_season_calendar.dart';
import 'package:dvcr/services/favorite_team_calendar_service.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match({
  required String id,
  required DateTime date,
  String team1 = 'CS Sedan Ardennes',
  String team2 = 'Épernay',
  String competition = 'Régional 1',
  String? youtubeUrl,
  String? adresse,
}) {
  return MatchModel(
    id: id,
    team1: team1,
    team2: team2,
    date: date,
    competition: competition,
    status: MatchStatus.upcoming,
    youtubeUrl: youtubeUrl,
    adresse: adresse,
  );
}

class _Gate implements SeasonCalendarGateway {
  SeasonCalendarAccess access = SeasonCalendarAccess.granted;
  String? calendar = 'cal-1';
  final events = <String, SeasonCalendarDraft>{};
  int seq = 0;
  int creates = 0;
  int updates = 0;
  int deletes = 0;

  @override
  Future<SeasonCalendarAccess> ensureAccess() async => access;

  @override
  Future<String?> resolveCalendarId(String? preferredId) async => calendar;

  @override
  Future<String?> createEvent(
    String calendarId,
    SeasonCalendarDraft draft,
  ) async {
    creates++;
    final id = 'e${++seq}';
    events[id] = draft;
    return id;
  }

  @override
  Future<bool> updateEvent(
    String calendarId,
    String eventId,
    SeasonCalendarDraft draft,
  ) async {
    updates++;
    if (!events.containsKey(eventId)) return false;
    events[eventId] = draft;
    return true;
  }

  @override
  Future<bool> deleteEvent(String calendarId, String eventId) async {
    deletes++;
    return events.remove(eventId) != null;
  }
}

void main() {
  final now = DateTime(2026, 10, 11, 12);
  // 5 sept. 2026, 16:30 UTC = 18:30 à Paris (heure d’été).
  final kickoff = DateTime.utc(2026, 9, 5, 16, 30);

  test('début = coup d’envoi − 30 min, fin = coup d’envoi + 2 h', () {
    final match = _match(
      id: 'm1',
      date: kickoff,
      adresse: 'Stade Paul Chandon, Épernay',
      youtubeUrl: 'https://www.youtube.com/watch?v=abc',
    );
    final draft = seasonCalendarDraft(match)!;
    expect(draft.start, kickoff.subtract(const Duration(minutes: 30)));
    expect(draft.end, kickoff.add(const Duration(hours: 2)));
    expect(draft.title, 'Avant-match DVCR · Sedan – Épernay');
    expect(draft.notes, contains('18:30'));
    expect(draft.notes.toLowerCase(), isNot(contains('30 min')));
    expect(draft.notes, contains('Stade Paul Chandon'));
    expect(draft.notes, contains('https://www.youtube.com/watch?v=abc'));
    expect(draft.url, 'https://www.youtube.com/watch?v=abc');
  });

  test('heure inconnue : pas d’événement, pas d’heure inventée', () {
    final match = _match(id: 'tba', date: DateTime.utc(2026, 11, 8));
    expect(seasonCalendarDraft(match), isNull);
  });

  test('calendrier : celui déjà utilisé, sinon le défaut', () {
    const choices = [
      SeasonCalendarChoice(id: 'birthdays'),
      SeasonCalendarChoice(id: 'icloud', isDefault: true),
      SeasonCalendarChoice(id: 'read', readOnly: true),
    ];
    expect(pickSeasonCalendarId(choices, 'birthdays'), 'birthdays');
    expect(pickSeasonCalendarId(choices, 'absent'), 'icloud');
    expect(
      pickSeasonCalendarId(
        const [SeasonCalendarChoice(id: 'only', readOnly: true)],
        null,
      ),
      isNull,
    );
  });

  test('première synchro puis mise à jour sans doublon', () async {
    final gate = _Gate();
    final store = MemorySeasonCalendarSyncStore();
    var catalog = <MatchModel>[
      _match(id: 'a', date: DateTime(2026, 11, 7, 18, 30), team2: 'Épernay'),
      _match(
        id: 'b',
        date: DateTime(2026, 11, 21, 15),
        team2: 'Reims Sainte-Anne',
        competition: 'Coupe de France',
      ),
      _match(
        id: 'r2',
        date: DateTime(2026, 11, 14, 15),
        competition: 'Régional 2',
        team2: 'Réserve X',
      ),
      _match(
        id: 'other',
        date: DateTime(2026, 11, 7, 18),
        team1: 'Reims Sainte-Anne',
        team2: 'Troyes',
      ),
    ];

    Future<List<MatchModel>> load(DateTime _, DateTime __) async => catalog;

    final first = await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: 'CSSA',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: load,
    );
    expect(first.status, FavoriteTeamCalendarStatus.synced);
    expect(first.added, 2);
    expect(first.alreadySynced, isFalse);
    expect(gate.creates, 2);
    expect(store.snapshot.hasEventsFor('CS Sedan Ardennes'), isTrue);
    final idA = store.snapshot.eventsFor('Sedan')['a']!.eventId;
    expect(gate.events[idA]!.title, contains('Sedan – Épernay'));
    expect(
      gate.events[idA]!.start,
      DateTime(2026, 11, 7, 18, 30).subtract(const Duration(minutes: 30)),
    );

    final same = await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: 'CS Sedan Ardennes',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: load,
    );
    expect(same.added, 0);
    expect(same.updated, 0);
    expect(same.removed, 0);
    expect(same.alreadySynced, isTrue);
    expect(gate.creates, 2);
    expect(
      FavoriteTeamCalendarService.userMessage(same),
      'Calendrier déjà à jour.',
    );

    catalog = [
      _match(id: 'a', date: DateTime(2026, 11, 7, 20), team2: 'Épernay'),
      catalog[1],
    ];
    final moved = await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: 'CSSA',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: load,
    );
    expect(moved.updated, 1);
    expect(moved.added, 0);
    expect(gate.creates, 2);
    expect(store.snapshot.eventsFor('sedan')['a']!.eventId, idA);
    expect(
      gate.events[idA]!.start,
      DateTime(2026, 11, 7, 20).subtract(const Duration(minutes: 30)),
    );

    catalog = [catalog[1]];
    final dropped = await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: 'CSSA',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: load,
    );
    expect(dropped.removed, 1);
    expect(gate.events.containsKey(idA), isFalse);
    expect(store.snapshot.eventsFor('CSSA').containsKey('a'), isFalse);
    expect(store.snapshot.eventsFor('CSSA').containsKey('b'), isTrue);
  });

  test('un match déjà passé n’est pas retiré du calendrier', () async {
    final gate = _Gate();
    final store = MemorySeasonCalendarSyncStore();
    store.snapshot = SeasonCalendarSyncSnapshot(
      calendarId: 'cal-1',
      teams: {
        'sedan': {
          'old': StoredSeasonEvent(
            matchId: 'old',
            eventId: 'old-ev',
            fingerprint: 'kept',
            start: DateTime.utc(2026, 9, 1, 16),
          ),
        },
      },
    );
    final next = await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: 'CSSA',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: (_, __) async => [
        _match(id: 'soon', date: DateTime(2026, 12, 5, 18)),
      ],
    );
    expect(next.added, 1);
    expect(next.removed, 0);
    expect(gate.deletes, 0);
    expect(store.snapshot.eventsFor('CSSA').containsKey('old'), isTrue);
  });

  test('needsDeviceUpdate : détecte horaire / matchs changés', () async {
    final store = MemorySeasonCalendarSyncStore();
    var catalog = <MatchModel>[
      _match(id: 'a', date: DateTime(2026, 11, 7, 18, 30), team2: 'Épernay'),
      _match(
        id: 'b',
        date: DateTime(2026, 11, 21, 15),
        team2: 'Reims Sainte-Anne',
      ),
    ];
    Future<List<MatchModel>> load(DateTime _, DateTime __) async => catalog;

    final gate = _Gate();
    await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: 'CSSA',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: load,
    );
    expect(
      await FavoriteTeamCalendarService.needsDeviceUpdate(
        favoriteTeam: 'CSSA',
        now: now,
        store: store,
        loadMatches: load,
      ),
      isFalse,
    );

    catalog = [
      _match(id: 'a', date: DateTime(2026, 11, 7, 20), team2: 'Épernay'),
      catalog[1],
    ];
    expect(
      await FavoriteTeamCalendarService.needsDeviceUpdate(
        favoriteTeam: 'CSSA',
        now: now,
        store: store,
        loadMatches: load,
      ),
      isTrue,
    );

    catalog = [catalog[1]];
    expect(
      await FavoriteTeamCalendarService.needsDeviceUpdate(
        favoriteTeam: 'CSSA',
        now: now,
        store: store,
        loadMatches: load,
      ),
      isTrue,
    );
  });

  test('aucun horaire connu, permission refusée, équipe vide', () async {
    final gate = _Gate();
    final store = MemorySeasonCalendarSyncStore();
    final unknown = await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: 'CSSA',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: (_, __) async => [
        _match(id: 'tba', date: DateTime(2026, 11, 8)),
      ],
    );
    expect(unknown.status, FavoriteTeamCalendarStatus.kickoffUnknown);
    expect(gate.creates, 0);

    gate.access = SeasonCalendarAccess.denied;
    final denied = await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: 'CSSA',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: (_, __) async => [
        _match(id: 'ok', date: DateTime(2026, 11, 8, 18)),
      ],
    );
    expect(denied.status, FavoriteTeamCalendarStatus.permissionDenied);
    expect(store.snapshot.calendarId, isNull);

    final empty = await FavoriteTeamCalendarService.syncToDevice(
      favoriteTeam: '   ',
      now: now,
      gateway: gate,
      store: store,
      loadMatches: (_, __) async => const [],
    );
    expect(empty.status, FavoriteTeamCalendarStatus.noFavoriteTeam);
  });
}

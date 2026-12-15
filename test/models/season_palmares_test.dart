import 'package:dvcr/models/fff_season_config.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/models/season_palmares.dart';
import 'package:dvcr/models/sedan_squad.dart';
import 'package:dvcr/screens/matches/matches_recap_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

SeasonPalmaresMatchDoc _doc({
  required String id,
  required DateTime date,
  String team1 = 'CSSA',
  String team2 = 'AS Test',
  String competition = 'Régional 1',
  String status = 'finished',
  String? fffSeason,
  String? hdm,
  bool showMotm = true,
  double? note,
  int votes = 0,
  bool fromR2 = false,
  List<Map<String, dynamic>>? events,
  int? score1,
  int? score2,
  String? logo1,
  Map<String, dynamic>? lineupHome,
  Map<String, dynamic>? extra,
}) {
  return SeasonPalmaresMatchDoc(
    id: id,
    fromR2: fromR2,
    data: {
      'date': date,
      'team1': team1,
      'team2': team2,
      'competition': competition,
      'status': status,
      if (fffSeason != null) 'fffSeason': fffSeason,
      if (hdm != null) 'manOfTheMatchName': hdm,
      'showMotm': showMotm,
      if (note != null) 'matchRatingAverage': note,
      if (votes > 0) 'matchRatingTotal': votes,
      if (events != null) 'events': events,
      if (score1 != null) 'score1': score1,
      if (score2 != null) 'score2': score2,
      if (logo1 != null) 'logo1': logo1,
      if (lineupHome != null) 'lineupHome': lineupHome,
      ...?extra,
    },
  );
}

void main() {
  final season = FffSeasonConfig.frenchFootballSeasonLabel(
    DateTime(2026, 8, 28),
  );

  test('saison calendaire août 2026 = 2026-2027', () {
    expect(season, '2026-2027');
  });

  test('moyenne = moyenne des notes de match, pas un histogramme', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(
          id: 'a',
          date: DateTime(2026, 8, 15, 18),
          team2: 'Épinal',
          note: 7.0,
          votes: 40,
          hdm: 'Koffi',
        ),
        _doc(
          id: 'b',
          date: DateTime(2026, 8, 22, 18),
          team2: 'Biesheim',
          note: 5.8,
          votes: 10,
          hdm: 'Koffi',
        ),
      ],
    );

    expect(palmares.ratedMatchCount, 2);
    expect(palmares.averageNote, closeTo(6.4, 0.001));
    expect(palmares.averageNoteLabel, '6,4');
    expect(palmares.hdm, hasLength(1));
    expect(palmares.hdm.first.name, 'Koffi');
    expect(palmares.hdm.first.count, 2);
    expect(palmares.noteHistory.first.fixtureLabel, 'Biesheim');
  });

  test('HDM : n° + ordre inversé + prénom seul → 1 ligne', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(
          id: 'a',
          date: DateTime(2026, 8, 15, 18),
          team1: 'CS Sedan Ardennes',
          hdm: '28 Julien Masson',
        ),
        _doc(
          id: 'b',
          date: DateTime(2026, 8, 22, 18),
          team1: 'CS Sedan Ardennes',
          hdm: '28 Julien Masson',
        ),
        _doc(
          id: 'c',
          date: DateTime(2026, 8, 29, 18),
          team1: 'CS Sedan Ardennes',
          hdm: '28 Julien Masson',
        ),
        _doc(
          id: 'd',
          date: DateTime(2026, 9, 5, 18),
          team1: 'CS Sedan Ardennes',
          hdm: 'Masson Julien',
        ),
        _doc(
          id: 'e',
          date: DateTime(2026, 9, 12, 18),
          team1: 'CS Sedan Ardennes',
          hdm: 'Julien',
        ),
      ],
    );

    expect(palmares.hdm, hasLength(1));
    expect(palmares.hdm.first.name, '28 Julien Masson');
    expect(palmares.hdm.first.count, 5);
  });

  test('buteurs : Y Nbadogot + Yeni Ngabakoto → 1 ligne', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(
          id: 'a',
          date: DateTime(2026, 8, 15, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'Y Nbadogot',
              'minute': 12,
            },
          ],
        ),
        _doc(
          id: 'b',
          date: DateTime(2026, 8, 22, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'Yeni Ngabakoto',
              'minute': 40,
            },
          ],
        ),
        _doc(
          id: 'c',
          date: DateTime(2026, 8, 29, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'Y. Nbadogot',
              'minute': 55,
            },
          ],
        ),
      ],
    );

    expect(palmares.scorers, hasLength(1));
    expect(palmares.scorers.single.name, 'Yeni Ngabakoto');
    expect(palmares.scorers.single.count, 3);
  });

  test('HDM : Y Nbadogot + Yeni Ngabakoto → 1 ligne', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(
          id: 'a',
          date: DateTime(2026, 8, 15, 18),
          team1: 'CS Sedan Ardennes',
          hdm: 'Y Nbadogot',
        ),
        _doc(
          id: 'b',
          date: DateTime(2026, 8, 22, 18),
          team1: 'CS Sedan Ardennes',
          hdm: 'Yeni Ngabakoto',
        ),
      ],
    );

    expect(palmares.hdm, hasLength(1));
    expect(palmares.hdm.single.name, 'Yeni Ngabakoto');
    expect(palmares.hdm.single.count, 2);
  });

  test('buteurs : D.Gueye / D Gueye + Douada Gueye → 1 ligne', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(
          id: 'a',
          date: DateTime(2026, 8, 15, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'D.Gueye',
              'minute': 10,
            },
          ],
        ),
        _doc(
          id: 'b',
          date: DateTime(2026, 8, 22, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'D Gueye',
              'minute': 33,
            },
          ],
        ),
        _doc(
          id: 'c',
          date: DateTime(2026, 8, 29, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'Douada Gueye',
              'minute': 61,
            },
          ],
        ),
        _doc(
          id: 'd',
          date: DateTime(2026, 9, 5, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': '18 Douada Gueye',
              'minute': 88,
            },
          ],
        ),
      ],
    );

    expect(palmares.scorers, hasLength(1));
    expect(palmares.scorers.single.name, '18 Douada Gueye');
    expect(palmares.scorers.single.count, 4);
  });

  test('buteurs : prénom / nom / n° du même joueur → 1 ligne', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(
          id: 'a',
          date: DateTime(2026, 8, 15, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'Julien',
              'minute': 12,
            },
          ],
        ),
        _doc(
          id: 'b',
          date: DateTime(2026, 8, 22, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'Masson Julien',
              'minute': 40,
            },
          ],
        ),
        _doc(
          id: 'c',
          date: DateTime(2026, 8, 29, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': '28 Julien Masson',
              'minute': 70,
            },
          ],
        ),
        _doc(
          id: 'd',
          date: DateTime(2026, 9, 5, 18),
          team1: 'CS Sedan Ardennes',
          events: [
            {
              'type': 'goal',
              'team': 'CS Sedan Ardennes',
              'player': 'Koffi',
              'minute': 8,
            },
          ],
        ),
      ],
    );

    expect(palmares.scorers, hasLength(2));
    expect(palmares.scorers.first.name, '28 Julien Masson');
    expect(palmares.scorers.first.count, 3);
    expect(palmares.scorers.last.name, 'Koffi');
    expect(palmares.scorers.last.count, 1);
  });

  test('ignore un match hors saison et un HDM masqué', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(
          id: 'old',
          date: DateTime(2026, 3, 10, 18),
          fffSeason: '2025-2026',
          note: 9,
          votes: 99,
          hdm: 'Ancien',
        ),
        _doc(
          id: 'hidden',
          date: DateTime(2026, 8, 16, 18),
          hdm: 'Secret',
          showMotm: false,
          note: 6,
          votes: 12,
        ),
      ],
    );

    expect(palmares.hdm, isEmpty);
    expect(palmares.ratedMatchCount, 1);
    expect(palmares.noteHistory.single.matchId, 'hidden');
  });

  test('Récap R1 ignore amicaux et coupes', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      scope: SeasonRecapScope.r1,
      docs: [
        _doc(
          id: 'r1',
          date: DateTime(2026, 8, 22, 18),
          competition: 'Régional 1',
          note: 7,
          votes: 20,
          hdm: 'Koffi',
        ),
        _doc(
          id: 'amical',
          date: DateTime(2026, 8, 8, 18),
          competition: 'Match Amical',
          note: 9,
          votes: 50,
          hdm: 'AmicalStar',
        ),
        _doc(
          id: 'cdf',
          date: DateTime(2026, 8, 29, 18),
          competition: 'Coupe de France',
          note: 8,
          votes: 30,
          hdm: 'CoupeStar',
        ),
      ],
    );

    expect(palmares.ratedMatchCount, 1);
    expect(palmares.noteHistory.single.matchId, 'r1');
    expect(palmares.hdm.single.name, 'Koffi');
  });

  test('HDM R1 n’apparaît pas dans le récap R2', () {
    final docs = [
      _doc(
        id: 'r1_match',
        date: DateTime(2026, 9, 5, 18),
        team1: 'CS Sedan Ardennes',
        competition: 'Régional 1',
        hdm: 'Yannis',
        note: 7.5,
        votes: 20,
        score1: 2,
        score2: 0,
        events: [
          {
            'type': 'goal',
            'player': 'Yannis',
            'team': 'CS Sedan Ardennes',
            'minute': 12,
          },
        ],
      ),
      _doc(
        id: 'r2_match',
        date: DateTime(2026, 9, 6, 15),
        team1: 'CS Sedan Ardennes',
        competition: 'Régional 2',
        fromR2: true,
        hdm: 'Lucas',
        note: 6.0,
        votes: 8,
        score1: 1,
        score2: 1,
        events: [
          {
            'type': 'goal',
            'player': 'Lucas',
            'team': 'CS Sedan Ardennes',
            'minute': 55,
          },
        ],
      ),
    ];

    final r1 = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      scope: SeasonRecapScope.r1,
      docs: docs,
    );
    final r2 = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      scope: SeasonRecapScope.r2,
      docs: docs,
    );

    expect(r1.hdm.map((e) => e.name), ['Yannis']);
    expect(r1.scorers.map((e) => e.name), ['Yannis']);
    expect(r1.hdm.any((e) => e.name == 'Lucas'), isFalse);

    expect(r2.hdm.map((e) => e.name), ['Lucas']);
    expect(r2.scorers.map((e) => e.name), ['Lucas']);
    expect(r2.hdm.any((e) => e.name == 'Yannis'), isFalse);
    expect(r2.scorers.any((e) => e.name == 'Yannis'), isFalse);
  });

  test('fiche R2 mal placée dans matches (competition R2) va au scope R2', () {
    final docs = [
      _doc(
        id: 'fff_r2_123',
        date: DateTime(2026, 9, 12, 15),
        competition: 'Régional 2',
        fromR2: false,
        hdm: 'ReserveStar',
      ),
    ];

    final r1 = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      scope: SeasonRecapScope.r1,
      docs: docs,
    );
    final r2 = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      scope: SeasonRecapScope.r2,
      docs: docs,
    );

    expect(r1.hdm, isEmpty);
    expect(r2.hdm.single.name, 'ReserveStar');
  });

  test('Coupes isolées du championnat', () {
    final docs = [
      _doc(
        id: 'r1',
        date: DateTime(2026, 9, 1, 18),
        team1: 'CS Sedan Ardennes',
        competition: 'Régional 1',
        hdm: 'Champ',
      ),
      _doc(
        id: 'cdf',
        date: DateTime(2026, 9, 8, 20),
        team1: 'CS Sedan Ardennes',
        competition: 'Coupe de France',
        hdm: 'Coupeur',
        events: [
          {
            'type': 'goal',
            'player': 'Coupeur',
            'team': 'CS Sedan Ardennes',
            'minute': 70,
          },
        ],
        score1: 1,
        score2: 0,
      ),
    ];

    final cups = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      scope: SeasonRecapScope.cups,
      docs: docs,
    );
    expect(cups.hdm.single.name, 'Coupeur');
    expect(cups.scorers.single.name, 'Coupeur');
    expect(cups.hdm.any((e) => e.name == 'Champ'), isFalse);
  });

  test('empty si rien à afficher', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(id: 'bare', date: DateTime(2026, 8, 8, 18)),
      ],
    );
    expect(palmares.isEmpty, isTrue);
  });

  test('HDM classés par nombre de titres puis match le plus récent', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      docs: [
        _doc(
          id: '1',
          date: DateTime(2026, 8, 8, 18),
          team2: 'A',
          hdm: 'Alpha',
        ),
        _doc(
          id: '2',
          date: DateTime(2026, 8, 15, 18),
          team2: 'B',
          hdm: 'Bravo',
        ),
        _doc(
          id: '3',
          date: DateTime(2026, 8, 22, 18),
          team2: 'C',
          hdm: 'Alpha',
        ),
      ],
    );
    expect(palmares.hdm.map((e) => e.name).toList(), ['Alpha', 'Bravo']);
    expect(palmares.hdm.first.matches.first.fixtureLabel, 'C');
  });

  test('MatchModel helper still builds from DateTime maps', () {
    final match = _doc(
      id: 'x',
      date: DateTime(2026, 8, 29, 18),
    ).toMatchModel();
    expect(match, isNotNull);
    expect(match!.status, MatchStatus.finished);
  });

  test('matchesRecapScope : R1 / R2 / coupe mutuellement exclusifs', () {
    final r1 = MatchModel(
      id: 'a',
      team1: 'CSSA',
      team2: 'X',
      date: DateTime(2026, 9, 1),
      competition: 'Régional 1',
      status: MatchStatus.finished,
    );
    final r2 = MatchModel(
      id: 'fff_r2_9',
      team1: 'CSSA',
      team2: 'Y',
      date: DateTime(2026, 9, 1),
      competition: 'Régional 2',
      status: MatchStatus.finished,
    );
    final cup = MatchModel(
      id: 'c',
      team1: 'CSSA',
      team2: 'Z',
      date: DateTime(2026, 9, 1),
      competition: 'Coupe de France',
      status: MatchStatus.finished,
    );

    expect(
      SeasonPalmares.matchesRecapScope(r1, SeasonRecapScope.r1),
      isTrue,
    );
    expect(
      SeasonPalmares.matchesRecapScope(r1, SeasonRecapScope.r2),
      isFalse,
    );
    expect(
      SeasonPalmares.matchesRecapScope(r2, SeasonRecapScope.r1),
      isFalse,
    );
    expect(
      SeasonPalmares.matchesRecapScope(r2, SeasonRecapScope.r2, fromR2: true),
      isTrue,
    );
    expect(
      SeasonPalmares.matchesRecapScope(cup, SeasonRecapScope.cups),
      isTrue,
    );
    expect(
      SeasonPalmares.matchesRecapScope(cup, SeasonRecapScope.r1),
      isFalse,
    );
  });

  test('R2 ne mélange pas le HDM R1 dans ses cartes match', () {
    final docs = [
      _doc(
        id: 'r1_match',
        date: DateTime(2026, 9, 5, 18),
        team1: 'CS Sedan Ardennes',
        competition: 'Régional 1',
        hdm: 'Yannis',
        score1: 1,
        score2: 0,
      ),
      _doc(
        id: 'r2_match',
        date: DateTime(2026, 9, 6, 15),
        team1: 'CS Sedan Ardennes',
        competition: 'Régional 2',
        fromR2: true,
        hdm: 'Lucas',
        score1: 0,
        score2: 0,
      ),
    ];
    final r2 = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      scope: SeasonRecapScope.r2,
      docs: docs,
    );
    expect(r2.scope.showsSeasonBoards, isFalse);
    expect(r2.matchRecaps.map((e) => e.hdmName), ['Lucas']);
    expect(r2.hdm.map((e) => e.name), ['Lucas']);
    expect(SeasonRecapScope.r1.showsSeasonBoards, isTrue);
    expect(SeasonRecapScope.cups.showsSeasonBoards, isTrue);
  });

  test('coach et staff sortent des cartons, le joueur reste', () {
    final squad = SedanSquad(
      players: [
        const SedanSquadPlayer(
          id: 'phil',
          name: 'Philippoteaux',
          position: 'COACH',
        ),
        const SedanSquadPlayer(
          id: 'ham',
          name: 'Hamidou Traoré',
          number: 25,
          position: 'ATT',
          photoUrl: 'https://cdn.example/hamidou.jpg',
        ),
        const SedanSquadPlayer(
          id: 'lam',
          name: 'S. Lam',
          position: 'STAFF',
        ),
      ],
    );
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      squad: squad,
      docs: [
        _doc(
          id: 'cards',
          date: DateTime(2026, 9, 12, 18),
          team1: 'CS Sedan Ardennes',
          logo1: 'https://cdn.example/cssa.png',
          hdm: '25 Hamidou Traoré',
          score1: 1,
          score2: 0,
          lineupHome: {
            'coach': 'Philippoteaux',
            'starters': ['25 Hamidou Traoré'],
          },
          events: [
            {
              'type': 'yellow',
              'player': 'Philippoteaux',
              'team': 'CS Sedan Ardennes',
              'minute': 40,
            },
            {
              'type': 'yellow',
              'player': '25 Hamidou Traoré',
              'team': 'CS Sedan Ardennes',
              'minute': 55,
              'playerId': 'ham',
            },
            {
              'type': 'yellow',
              'player': 'S. LAM',
              'team': 'CS Sedan Ardennes',
              'minute': 70,
              'role': 'coach',
            },
            {
              'type': 'goal',
              'player': '25 Hamidou Traoré',
              'team': 'CS Sedan Ardennes',
              'minute': 12,
              'playerId': 'ham',
            },
          ],
          extra: {
            'motmVoteWinnerLogo': 'https://cdn.example/blason-equipe.png',
            'motmVoteWinnerId': 'cand-ham',
            'motmVoteCandidates': [
              {'id': 'cand-ham', 'playerId': 'ham', 'name': '25 Hamidou Traoré'},
            ],
          },
        ),
      ],
    );

    expect(palmares.yellowCards.map((e) => e.name), ['25 Hamidou Traoré']);
    expect(palmares.scorers.map((e) => e.name), ['25 Hamidou Traoré']);
    expect(palmares.hdm.map((e) => e.name), ['25 Hamidou Traoré']);
    expect(palmares.hdm.single.photoUrl, 'https://cdn.example/hamidou.jpg');
    expect(palmares.hdm.single.photoUrl, isNot('https://cdn.example/blason-equipe.png'));
    expect(palmares.yellowCards.single.photoUrl, 'https://cdn.example/hamidou.jpg');
    expect(palmares.scorers.single.crestUrl, 'https://cdn.example/cssa.png');
    expect(palmares.scorers.single.clubName, 'CS Sedan Ardennes');
    expect(palmares.matchRecaps.single.sedanScorers, ['25 Hamidou Traoré']);
  });

  test('sans photo stockée le portrait reste vide et le blason du club est posé', () {
    final palmares = SeasonPalmares.fromMatchDocs(
      seasonLabel: season,
      squad: const SedanSquad(
        players: [
          SedanSquadPlayer(id: 'y', name: 'Yannis Khencoul', position: 'MIL'),
        ],
      ),
      docs: [
        _doc(
          id: 'nophoto',
          date: DateTime(2026, 9, 19, 18),
          team1: 'CS Sedan Ardennes',
          logo1: 'https://cdn.example/cssa.png',
          hdm: '10 Yannis Khencoul',
          extra: {
            'motmVoteWinnerLogo': 'https://cdn.example/blason-equipe.png',
          },
        ),
      ],
    );
    expect(palmares.hdm.single.photoUrl, isNull);
    expect(palmares.hdm.single.crestUrl, 'https://cdn.example/cssa.png');
    expect(palmares.hdm.single.clubName, 'CS Sedan Ardennes');
  });

  test('initiales de secours ignorent le numéro', () {
    expect(recapAvatarInitials('28 JULIEN MASSON'), 'JM');
    expect(recapAvatarInitials('5 Idrissa Mane'), 'IM');
    expect(recapAvatarInitials('KHENCHOUL Yannis'), 'KY');
  });
}

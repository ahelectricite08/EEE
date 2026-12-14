import 'package:dvcr/features/community/domain/tribune_hub.dart';
import 'package:dvcr/features/community/presentation/widgets/tribune_chat_strip.dart';
import 'package:dvcr/features/community/presentation/widgets/tribune_hub_view.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match({
  required DateTime date,
  String team1 = 'CS Sedan Ardennes',
  String team2 = 'Charleville',
  MatchStatus status = MatchStatus.upcoming,
  int? score1,
  int? score2,
  String competition = 'Régional 1',
}) {
  return MatchModel(
    id: 'm1',
    team1: team1,
    team2: team2,
    date: date,
    competition: competition,
    status: status,
    score1: score1,
    score2: score2,
  );
}

void main() {
  final now = DateTime(2026, 12, 12, 17);

  group('carte en direct', () {
    test('match CSSA dans les 3 h : coup d’envoi, pas de score inventé', () {
      final live = tribuneLiveFor(
        live: LiveHubState.empty,
        matches: [_match(date: DateTime(2026, 12, 12, 18, 30))],
        events: const [],
        now: now,
      );
      expect(live, isNotNull);
      expect(live!.kind, TribuneLiveKind.match);
      expect(live.onAir, isFalse);
      expect(live.hasScore, isFalse);
      expect(live.statusLabel, contains('COUP'));
      expect(live.team1, 'CS Sedan Ardennes');
    });

    test('trop tôt, terminé, ou sans Sedan : pas de carte', () {
      expect(
        tribuneLiveFor(
          live: LiveHubState.empty,
          matches: [_match(date: DateTime(2026, 12, 12, 22))],
          events: const [],
          now: now,
        ),
        isNull,
      );
      expect(
        tribuneLiveFor(
          live: LiveHubState.empty,
          matches: [
            _match(
              date: DateTime(2026, 12, 12, 15),
              status: MatchStatus.finished,
              score1: 1,
              score2: 0,
            ),
          ],
          events: const [],
          now: now,
        ),
        isNull,
      );
      expect(
        tribuneLiveFor(
          live: LiveHubState.empty,
          matches: [
            _match(
              date: DateTime(2026, 12, 12, 18),
              team1: 'Reims',
              team2: 'Charleville',
            ),
          ],
          events: const [],
          now: now,
        ),
        isNull,
      );
    });

    test('score affiché seulement s’il est dans les données', () {
      final withScore = tribuneLiveFor(
        live: LiveHubState.empty,
        matches: [
          _match(
            date: now.subtract(const Duration(minutes: 40)),
            status: MatchStatus.live,
            score1: 2,
            score2: 1,
          ),
        ],
        events: const [],
        now: now,
      );
      expect(withScore!.hasScore, isTrue);
      expect(withScore.scoreHome, 2);
      expect(withScore.scoreAway, 1);

      final bare = tribuneLiveFor(
        live: LiveHubState.empty,
        matches: [
          _match(
            date: now.subtract(const Duration(minutes: 40)),
            status: MatchStatus.live,
          ),
        ],
        events: const [],
        now: now,
      );
      expect(bare!.onAir, isTrue);
      expect(bare.hasScore, isFalse);
    });

    test('hub match : minute et score du direct', () {
      final live = tribuneLiveFor(
        live: const LiveHubState(
          isMatchLive: true,
          isEmissionLive: false,
          scoreHome: 1,
          scoreAway: 0,
          minute: 67,
          matchTeam1: 'CS Sedan Ardennes',
          matchTeam2: 'Charleville',
          liveMatchId: 'm1',
        ),
        matches: [
          _match(
            date: now.subtract(const Duration(minutes: 70)),
            status: MatchStatus.live,
            score1: 9,
            score2: 9,
          ),
        ],
        events: const [],
        now: now,
      );
      expect(live!.onAir, isTrue);
      expect(live.statusLabel, "67'");
      expect(live.scoreHome, 1);
      expect(live.scoreAway, 0);
    });

    test('émission à l’antenne : titre et spectateurs, pas un score', () {
      final live = tribuneLiveFor(
        live: const LiveHubState(
          isMatchLive: false,
          isEmissionLive: true,
          emissionTitle: 'Le Débrief',
          emissionViewers: 42,
        ),
        matches: const [],
        events: const [],
        now: now,
      );
      expect(live!.kind, TribuneLiveKind.emission);
      expect(live.title, 'Le Débrief');
      expect(live.viewers, 42);
      expect(live.hasScore, isFalse);
    });

    test('créneau calendrier émission, seulement avec un lien direct', () {
      CalendarEvent event({String? youtube}) => CalendarEvent(
            id: 'e',
            title: 'Carton Rouge',
            category: 'emission',
            startsAt: now.subtract(const Duration(minutes: 15)),
            endsAt: now.add(const Duration(hours: 1)),
            youtubeUrl: youtube,
          );
      final onAir = tribuneLiveFor(
        live: LiveHubState.empty,
        matches: const [],
        events: [event(youtube: 'https://youtu.be/abc')],
        now: now,
      );
      expect(onAir!.kind, TribuneLiveKind.emission);
      expect(onAir.title, 'Carton Rouge');
      expect(
        tribuneLiveFor(
          live: LiveHubState.empty,
          matches: const [],
          events: [event()],
          now: now,
        ),
        isNull,
      );
    });
  });

  group('sondage', () {
    test('absent sans sondage visible', () {
      expect(tribunePollFrom(null), isNull);
      expect(tribunePollFrom(const {}), isNull);
      expect(
        tribunePollFrom(const {
          'pollStatus': 'active',
          'pollOptions': <Map<String, dynamic>>[],
        }),
        isNull,
      );
    });

    test('présent : un tap suffit, % si le dépouillement est autorisé', () {
      final poll = tribunePollFrom(const {
        'pollStatus': 'active',
        'pollTitle': 'Meilleur but',
        'pollRevealResults': true,
        'pollSessionId': 's1',
        'pollOptions': [
          {'id': 'option_1', 'label': 'Diallo'},
          {'id': 'option_2', 'label': 'Barry'},
        ],
        'pollCounts': {'option_1': 3, 'option_2': 1},
        'pollTotal': 4,
      });
      expect(poll, isNotNull);
      expect(poll!.title, 'Meilleur but');
      expect(poll.active, isTrue);
      expect(poll.showsPercent, isFalse);
      expect(tribunePollShowsPercent(poll), isTrue);
      expect(poll.percentOf(poll.options.first), 75);
    });

    test('clos et masqué par l’admin : section omise', () {
      expect(
        tribunePollFrom(const {
          'pollStatus': 'closed',
          'pollRevealResults': false,
          'pollOptions': [
            {'id': 'option_1', 'label': 'A'},
            {'id': 'option_2', 'label': 'B'},
          ],
          'pollTotal': 2,
        }),
        isNull,
      );
    });
  });

  group('salons verrouillés', () {
    const locked = TribuneSalon(
      id: 'adh',
      name: 'Adhérents',
      adherentsOnly: true,
    );
    const open = TribuneSalon(id: 'general', name: 'Général');

    test('adhérent ou staff : ouvert, sinon cadenas', () {
      expect(
        tribuneSalonAccess(locked, isAdherent: false, isStaff: false),
        TribuneSalonAccess.adherentsOnly,
      );
      expect(
        tribuneSalonAccess(locked, isAdherent: true, isStaff: false),
        TribuneSalonAccess.open,
      );
      expect(
        tribuneSalonAccess(locked, isAdherent: false, isStaff: true),
        TribuneSalonAccess.open,
      );
      expect(
        tribuneSalonAccess(open, isAdherent: false, isStaff: false),
        TribuneSalonAccess.open,
      );
    });
  });

  group('top supporters', () {
    test('exclut le staff, garde supporters et adhérents', () {
      final top = tribuneTopSupporters([
        {
          'uid': 'admin',
          'xp': 4000,
          'firstName': 'Axel',
          'role': 'admin',
          'isAdherentActive': true,
        },
        {
          'uid': 'bene',
          'xp': 3000,
          'firstName': 'Sam',
          'roles': ['teamDvcr'],
        },
        {
          'uid': 'ed',
          'xp': 2500,
          'firstName': 'Eve',
          'role': 'editor',
        },
        {
          'uid': 'cm',
          'xp': 2200,
          'firstName': 'Cam',
          'role': 'community_manager',
        },
        {
          'uid': 'modo',
          'xp': 2100,
          'firstName': 'Mo',
          'role': 'moderateur',
        },
        {
          'uid': 'lea',
          'xp': 900,
          'firstName': 'Léa',
          'role': 'supporter',
          'isAdherentActive': true,
        },
        {
          'uid': 'tom',
          'xp': 800,
          'firstName': 'Tom',
          'role': 'supporter',
        },
      ]);
      expect(top.map((s) => s.uid).toList(), ['lea', 'tom']);
      expect(top.first.isAdherent, isTrue);
    });
  });

  group('activité', () {
    test('spectateurs, sinon le fil', () {
      expect(
        tribuneActivityLabel(viewers: 12, now: now),
        '12 connectés',
      );
      expect(
        tribuneActivityLabel(
          viewers: 0,
          lastMessageAt: now.subtract(const Duration(minutes: 4)),
          now: now,
        ),
        'il y a 4 min',
      );
      expect(
        tribuneActivityLabel(viewers: 0, messageCount: 3, now: now),
        '3 messages',
      );
    });
  });

  group('page', () {
    Future<void> pump(WidgetTester tester, TribuneHubView view) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: view)));
      await tester.pump();
    }

    testWidgets('jour calme : pas de direct, sondage absent, salon verrouillé',
        (tester) async {
      var opened = false;
      var adhered = false;
      await pump(
        tester,
        TribuneHubView(
          now: now,
          salons: [
            TribuneSalonSummary(
              salon: const TribuneSalon(id: 'general', name: 'Général'),
              lastAuthor: 'Léa',
              lastText: 'Allez Sedan',
              lastUid: 'u2',
              lastAt: now,
            ),
            const TribuneSalonSummary(
              salon: TribuneSalon(
                id: 'adh',
                name: 'Adhérents',
                adherentsOnly: true,
              ),
              lastText: 'secret du salon',
            ),
          ],
          supporters: const [
            TribuneSupporter(uid: 'u1', name: 'Léa M.', xp: 120),
          ],
          myUid: 'me',
          onOpenSalon: (_) => opened = true,
          onAdhere: () => adhered = true,
        ),
      );

      expect(find.byKey(const Key('tribune-title')), findsOneWidget);
      expect(find.text('LA TRIBUNE'), findsOneWidget);
      expect(find.text('DRAPEAU VERT CARTON ROUGE'), findsOneWidget);
      expect(find.text('COMMUNAUTÉ'), findsNothing);
      expect(find.byKey(const Key('tribune-live')), findsNothing);
      expect(find.byKey(const Key('tribune-poll')), findsNothing);
      expect(find.text('TOP SUPPORTERS'), findsOneWidget);
      expect(find.text('LES SALONS'), findsOneWidget);
      expect(find.textContaining('Allez Sedan'), findsOneWidget);
      expect(find.textContaining('secret'), findsNothing);
      expect(find.text('Adhère'), findsOneWidget);

      await tester.ensureVisible(find.text('Adhère'));
      await tester.tap(find.text('Adhère'));
      await tester.pump();
      expect(opened, isFalse);
      expect(adhered, isTrue);
    });

    testWidgets('jour de match et sondage : les deux sections', (tester) async {
      await pump(
        tester,
        TribuneHubView(
          now: now,
          live: const TribuneLive(
            kind: TribuneLiveKind.match,
            statusLabel: "67'",
            onAir: true,
            team1: 'CS Sedan Ardennes',
            team2: 'Charleville',
            scoreHome: 2,
            scoreAway: 1,
            competition: 'Régional 1',
          ),
          activityLabel: 'il y a 2 min',
          ticker: const [
            TribuneTickerMessage(author: 'Léa M.', text: 'Allez les verts'),
          ],
          poll: const TribunePoll(
            title: 'Meilleur but',
            options: [
              TribunePollOption(id: 'a', label: 'Diallo', votes: 3),
              TribunePollOption(id: 'b', label: 'Barry', votes: 1),
            ],
            total: 4,
            active: true,
          ),
          onVote: (_) {},
          onJoinLive: () {},
        ),
      );

      expect(find.byKey(const Key('tribune-live')), findsOneWidget);
      expect(find.text('2 – 1'), findsOneWidget);
      expect(find.text('Rejoindre'), findsOneWidget);
      expect(find.textContaining('Allez les verts'), findsOneWidget);
      expect(find.byKey(const Key('tribune-poll')), findsOneWidget);
      expect(find.text('75 %'), findsOneWidget);
      expect(find.text('25 %'), findsOneWidget);
    });
  });

  group('bandeau score dans le salon', () {
    TribuneChatStrip? strip({
      required String salon,
      LiveHubState live = LiveHubState.empty,
      List<MatchModel> matches = const [],
      DateTime? at,
    }) {
      return tribuneChatStrip(
        salonName: salon,
        live: live,
        matches: matches,
        events: const [],
        now: at ?? now,
      );
    }

    test('tribune en direct : score du hub, pas un salon à côté', () {
      const hub = LiveHubState(
        isMatchLive: true,
        isEmissionLive: false,
        scoreHome: 2,
        scoreAway: 1,
        matchTeam1: 'CS Sedan Ardennes',
        matchTeam2: 'Charleville',
        minute: 67,
        liveMatchId: 'm1',
      );
      final inTribune = strip(salon: 'Tribune DVCR', live: hub);
      expect(inTribune, isNotNull);
      expect(inTribune!.hasScore, isTrue);
      expect(inTribune.scoreHome, 2);
      expect(inTribune.scoreAway, 1);
      expect(inTribune.statusLabel, "67'");
      expect(inTribune.matchId, 'm1');
      expect(strip(salon: 'Mercato', live: hub), isNull);
      expect(strip(salon: 'R1 Homiris', live: hub), isNotNull);
      expect(strip(salon: "L'équipe réserve", live: hub), isNull);
    });

    test('avant-match : heure, aucun score inventé', () {
      final upcoming = strip(
        salon: 'Général',
        matches: [_match(date: DateTime(2026, 12, 12, 18, 30))],
      );
      expect(upcoming, isNotNull);
      expect(upcoming!.phase, TribuneChatStripPhase.upcoming);
      expect(upcoming.hasScore, isFalse);
      expect(upcoming.statusLabel, contains('À VENIR'));
      expect(
        strip(
          salon: 'Général',
          matches: [_match(date: DateTime(2026, 12, 12, 22))],
        ),
        isNull,
      );
    });

    test('après le coup de sifflet : TERMINÉ et le score réel', () {
      final done = strip(
        salon: 'Tribune DVCR',
        matches: [
          _match(
            date: DateTime(2026, 12, 12, 15),
            status: MatchStatus.finished,
            score1: 2,
            score2: 1,
          ),
        ],
      );
      expect(done, isNotNull);
      expect(done!.phase, TribuneChatStripPhase.finished);
      expect(done.statusLabel, 'TERMINÉ 2-1');
      expect(done.scoreHome, 2);
      expect(
        strip(
          salon: 'Tribune DVCR',
          matches: [
            _match(
              date: DateTime(2026, 12, 12, 15),
              status: MatchStatus.finished,
            ),
          ],
        )!
            .statusLabel,
        'TERMINÉ',
      );
      expect(
        strip(
          salon: 'Tribune DVCR',
          at: DateTime(2026, 12, 12, 22),
          matches: [
            _match(
              date: DateTime(2026, 12, 12, 15),
              status: MatchStatus.finished,
              score1: 2,
              score2: 1,
            ),
          ],
        ),
        isNull,
      );
    });

    test('émission : Tribune oui, Mercato non', () {
      const hub = LiveHubState(
        isMatchLive: false,
        isEmissionLive: true,
        emissionTitle: 'Avant-match',
      );
      final on = strip(salon: 'Tribune DVCR', live: hub);
      expect(on, isNotNull);
      expect(on!.phase, TribuneChatStripPhase.emission);
      expect(on.title, 'Avant-match');
      expect(on.hasScore, isFalse);
      expect(strip(salon: 'Mercato', live: hub), isNull);
    });

    testWidgets('les deux écussons sont sur la même ligne', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: TribuneChatStripBar(
                strip: TribuneChatStrip(
                  phase: TribuneChatStripPhase.live,
                  statusLabel: 'LIVE',
                  team1: 'CS Sedan Ardennes',
                  team2: 'EEEEEEEEE',
                  scoreHome: 0,
                  scoreAway: 0,
                ),
              ),
            ),
          ),
        ),
      );
      final crests = find.byType(DvcrClubCrest);
      expect(crests, findsNWidgets(2));
      final home = tester.getRect(crests.at(0));
      final away = tester.getRect(crests.at(1));
      expect((home.center.dy - away.center.dy).abs(), lessThan(0.5));
      expect(home.width, away.width);
      expect(home.height, away.height);
    });
  });
}

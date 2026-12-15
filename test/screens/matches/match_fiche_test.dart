import 'dart:io';

import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/screens/matches/match_fiche_chrome.dart';
import 'package:dvcr/screens/matches/match_fiche_logic.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// Samedi 16 janvier 2027, 17 h 30 à Paris (hiver, UTC+1).
final _kickoff = DateTime.utc(2027, 1, 16, 16, 30);

/// Lundi 14 décembre 2026, 12 h à Paris → « DANS 33j ».
final _now = DateTime.utc(2026, 12, 14, 11);

/// Kickoff dans la fenêtre prono/compo (J-3).
final _nearKickoff = _now.add(const Duration(days: 3));

MatchModel _match({
  String id = 'r1_epernay',
  String team1 = 'Sedan Ardennes CS',
  String team2 = 'Epernay Champagne RC',
  String competition = 'Régional 1',
  MatchStatus status = MatchStatus.upcoming,
  DateTime? date,
  int? score1,
  int? score2,
  String? youtubeUrl,
  String? statsState,
  Map<String, dynamic>? stats,
  bool earlyPublish = false,
}) {
  return MatchModel(
    id: id,
    team1: team1,
    team2: team2,
    date: date ?? _kickoff,
    competition: competition,
    status: status,
    score1: score1,
    score2: score2,
    youtubeUrl: youtubeUrl,
    statsState: statsState,
    stats: stats,
    earlyPublish: earlyPublish,
    lieu: 'Stade Louis Dugauguez',
    ville: 'Sedan',
  );
}

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final file in files) {
      final bytes = await File(file).readAsBytes();
      loader.addFont(
        Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
      );
    }
    await loader.load();
  }

  const inter = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'];
  const barlow = [
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
    'Black',
  ];
  await family('Inter', [for (final w in inter) 'google_fonts/Inter-$w.ttf']);
  await family(
    'BarlowCondensed',
    [for (final w in barlow) 'google_fonts/BarlowCondensed-$w.ttf'],
  );
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await _loadFonts();
  });

  group('onglets', () {
    test('sans stats : résumé, composition, prochain', () {
      final tabs = ficheTabsFor(_match());
      expect(tabs, [
        FicheTabId.resume,
        FicheTabId.composition,
        FicheTabId.prochain,
      ]);
      expect(ficheLegacyTabIndex(tabs, 0), 0);
      expect(ficheLegacyTabIndex(tabs, 1), 1);
      expect(ficheLegacyTabIndex(tabs, 2), 2);
    });

    test('stats publiées : onglet STATS entre composition et prochain', () {
      final tabs = ficheTabsFor(_match(
        statsState: 'published',
        stats: const {'possession1': 55, 'possession2': 45},
      ));
      expect(tabs, [
        FicheTabId.resume,
        FicheTabId.composition,
        FicheTabId.stats,
        FicheTabId.prochain,
      ]);
      expect(ficheLegacyTabIndex(tabs, 1), 1);
      expect(ficheLegacyTabIndex(tabs, 2), 3);
    });

    test('brouillon de stats : pas d’onglet', () {
      expect(
        ficheHasStatsTab(_match(
          statsState: 'draft',
          stats: const {'possession1': 55, 'possession2': 45},
        )),
        isFalse,
      );
    });
  });

  group('score', () {
    test('absent : aucun chiffre, même en direct', () {
      expect(
        ficheScoreLabel(
          status: MatchStatus.live,
          score1: null,
          score2: null,
          earlyPublish: false,
          kickoff: _kickoff,
          now: _now,
          liveLinked: true,
        ),
        isNull,
      );
    });

    test('0–0 réel est conservé', () {
      expect(
        ficheScoreLabel(
          status: MatchStatus.finished,
          score1: 0,
          score2: 0,
          earlyPublish: false,
          kickoff: _kickoff,
          now: _kickoff.add(const Duration(hours: 2)),
        ),
        '0 – 0',
      );
    });

    test('à venir : le score stocké reste caché', () {
      expect(
        ficheScoreLabel(
          status: MatchStatus.upcoming,
          score1: 2,
          score2: 1,
          earlyPublish: false,
          kickoff: _kickoff,
          now: _now,
        ),
        isNull,
      );
    });
  });

  group('raccourcis', () {
    test('trop tôt (avant J-7) : prono/compo visibles avec countdown', () {
      final s = ficheShortcuts(_match(), now: _now);
      expect(s.prono, isTrue);
      expect(s.pronoEnabled, isFalse);
      expect(s.pronoLabel, 'Prono dans 26 j');
      expect(s.compo, isTrue);
      expect(s.compoEnabled, isFalse);
      expect(s.compoLabel, 'Compo dans 26 j');
      expect(s.rappel, isTrue);
    });

    test('Sedan R1 dans la fenêtre : prono, compo, rappel', () {
      final s = ficheShortcuts(_match(date: _nearKickoff), now: _now);
      expect(s.prono, isTrue);
      expect(s.pronoEnabled, isTrue);
      expect(s.pronoLabel, 'Faire mon prono');
      expect(s.compo, isTrue);
      expect(s.compoEnabled, isTrue);
      expect(s.compoLabel, 'Faire ma compo');
      expect(s.rappel, isTrue);
    });

    test('R2 : pas de prono, pas de compo, rappel Sedan gardé', () {
      final s = ficheShortcuts(
        _match(
          id: 'fff_r2_rethel',
          competition: 'Régional 2',
          team2: 'Rethel',
          date: _nearKickoff,
        ),
        now: _now,
      );
      expect(s.prono, isFalse);
      expect(s.compo, isFalse);
      expect(s.rappel, isTrue);
    });

    test('autre club R1 : prono score oui, compo/rappel non', () {
      final s = ficheShortcuts(
        _match(
          team1: 'ASPTT Metz',
          team2: 'Thaon ES',
          date: _nearKickoff,
        ),
        now: _now,
      );
      expect(s.prono, isTrue);
      expect(s.compo, isFalse);
      expect(s.rappel, isFalse);
    });

    test('coupe Sedan : prono, pas de compo', () {
      final s = ficheShortcuts(
        _match(competition: 'Coupe de France', date: _nearKickoff),
        now: _now,
      );
      expect(s.prono, isTrue);
      expect(s.compo, isFalse);
      expect(s.rappel, isTrue);
    });

    test('direct : plus de Faire mon prono (relecture OK)', () {
      final live = ficheShortcuts(
        _match(status: MatchStatus.live, date: _nearKickoff),
        now: _now,
      );
      expect(live.prono, isTrue);
      expect(live.pronoLabel, 'Voir mon prono');
      expect(live.rappel, isFalse);

      final linked = ficheShortcuts(
        _match(date: _nearKickoff),
        now: _now,
        hub: const LiveHubState(
          isMatchLive: true,
          isEmissionLive: false,
          liveMatchId: 'r1_epernay',
        ),
      );
      expect(linked.prono, isTrue);
      expect(linked.pronoLabel, 'Voir mon prono');
      expect(linked.rappel, isFalse);
    });

    test('hub fermé : prono et compo masqués', () {
      final s = ficheShortcuts(
        _match(date: _nearKickoff),
        now: _now,
        pronoHubOpen: false,
      );
      expect(s.prono, isFalse);
      expect(s.compo, isFalse);
      expect(s.rappel, isTrue);
    });

    test('après le coup d’envoi : voir le prono, plus de compo ni de rappel', () {
      final s = ficheShortcuts(
        _match(status: MatchStatus.finished, score1: 2, score2: 0),
        now: _kickoff.add(const Duration(hours: 3)),
      );
      expect(s.prono, isTrue);
      expect(s.pronoLabel, 'Voir mon prono');
      expect(s.compo, isFalse);
      expect(s.rappel, isFalse);
    });

    test('compo fermée 24 h avant, prono encore ouvert', () {
      final kickoff = _now.add(const Duration(hours: 20));
      final s = ficheShortcuts(_match(date: kickoff), now: _now);
      expect(s.prono, isTrue);
      expect(s.pronoLabel, 'Faire mon prono');
      expect(s.compo, isFalse);
    });
  });

  test('pastille DANS 33j et heure 17h30', () {
    expect(ficheKickoffLabel(_kickoff), '17h30');
    expect(
      ficheStatusChip(
        phase: FichePhase.upcoming,
        kickoff: _kickoff,
        now: _now,
      ),
      'DANS 33j',
    );
  });

  testWidgets('le résumé affiche prono et compo, les cache en R2', (tester) async {
    Future<void> pump(MatchModel match) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FicheResumePanel(match: match, now: _now),
          ),
        ),
      );
    }

    await pump(_match(
      date: _nearKickoff,
      youtubeUrl: 'https://www.youtube.com/watch?v=dvcrlive1',
    ));
    expect(find.text('Faire mon prono'), findsOneWidget);
    expect(find.text('Faire ma compo'), findsOneWidget);
    expect(find.text('Rappel'), findsOneWidget);
    expect(find.text('C’EST À LA TÉLÉ !'), findsOneWidget);
    expect(find.text('REGARDER'), findsOneWidget);
    expect(find.text('Sur YouTube'), findsOneWidget);
    expect(find.text('RÉSUMÉ'), findsNothing);

    await pump(_match(youtubeUrl: null));
    expect(find.text('Prono dans 26 j'), findsOneWidget);
    expect(find.text('Compo dans 26 j'), findsOneWidget);
    expect(find.text('Faire mon prono'), findsNothing);
    expect(find.text('Faire ma compo'), findsNothing);

    await pump(_match(
      id: 'fff_r2_rethel',
      competition: 'Régional 2',
      date: _nearKickoff,
      youtubeUrl: null,
    ));
    expect(find.text('Faire mon prono'), findsNothing);
    expect(find.text('Faire ma compo'), findsNothing);
    expect(find.text('Rappel'), findsOneWidget);
    expect(find.text('C’EST À LA TÉLÉ !'), findsNothing);
    expect(find.text('REGARDER'), findsNothing);
  });

  testWidgets('bandeau d’onglets : STATS seulement si publiées', (tester) async {
    Future<void> pump(MatchModel match) async {
      final tabs = ficheTabsFor(match);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FicheTabStrip(tabs: tabs, selected: 0, onSelected: (_) {}),
          ),
        ),
      );
    }

    await pump(_match());
    expect(find.text('RÉSUMÉ'), findsOneWidget);
    expect(find.text('COMPOSITION'), findsOneWidget);
    expect(find.text('PROCHAIN'), findsOneWidget);
    expect(find.text('STATS'), findsNothing);

    await pump(_match(
      statsState: 'published',
      stats: const {'possession1': 55, 'possession2': 45},
    ));
    expect(find.text('STATS'), findsOneWidget);
  });
}

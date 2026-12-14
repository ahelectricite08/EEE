import 'package:flutter_test/flutter_test.dart';

import 'package:dvcr/models/official_sedan_lineup_draft.dart';
import 'package:dvcr/models/sedan_squad.dart';

SedanSquad _squad() => SedanSquad(
      players: [
        for (var i = 0; i < 20; i++)
          SedanSquadPlayer(
            id: 'p$i',
            name: 'Joueur$i',
            number: i + 1,
            position: i == 0
                ? 'GB'
                : i < 5
                    ? 'DEF'
                    : i < 10
                        ? 'MIL'
                        : 'ATT',
          ),
      ],
    );

void main() {
  test('phase XI jusqu’à 11, puis banc automatique', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft();
    for (var i = 0; i < 11; i++) {
      expect(d.phase, OfficialSedanLineupPhase.xi);
      expect(d.tapPlayer(squad.players[i]), isTrue);
    }
    expect(d.phase, OfficialSedanLineupPhase.bench);
    expect(d.starterIds.length, 11);
    expect(d.tapPlayer(squad.players[11]), isTrue);
    expect(d.benchIds, ['p11']);
  });

  test('plafond banc = 7 (slots éditeur historique)', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft(
      starterIds: [for (var i = 0; i < 11; i++) 'p$i'],
    );
    expect(d.phase, OfficialSedanLineupPhase.bench);
    for (var i = 11; i < 20; i++) {
      d.tapPlayer(squad.players[i]);
    }
    expect(d.benchIds.length, OfficialSedanLineupDraft.benchMax);
    expect(d.benchFull, isTrue);
  });

  test('retirer un titulaire ramène à Compose le XI', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft(
      starterIds: [for (var i = 0; i < 11; i++) 'p$i'],
      benchIds: ['p11'],
    );
    expect(d.phase, OfficialSedanLineupPhase.bench);
    d.tapPlayer(squad.players[0]);
    expect(d.phase, OfficialSedanLineupPhase.xi);
    expect(d.starterIds.length, 10);
    expect(d.benchIds, ['p11']);
  });

  test('en phase XI, un remplaçant est promu titulaire', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft(
      starterIds: [for (var i = 0; i < 10; i++) 'p$i'],
      benchIds: ['p15'],
    );
    expect(d.phase, OfficialSedanLineupPhase.xi);
    d.tapPlayer(squad.players[15]);
    expect(d.starterIds.contains('p15'), isTrue);
    expect(d.benchIds, isEmpty);
  });

  test('export titulaires trié GB → DEF → MIL → ATT', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft();
    d.tapPlayer(squad.players[12]); // ATT
    d.tapPlayer(squad.players[0]); // GB
    d.tapPlayer(squad.players[6]); // MIL
    expect(
      d.starterLineupNames(squad),
      ['1 Joueur0', '7 Joueur6', '13 Joueur12'],
    );
  });

  test('hydrate depuis les libellés compo (numéro + nom)', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft.fromNames(
      squad: squad,
      starters: ['1 Joueur0', 'Ghost', '2 Joueur1'],
      substitutes: ['12 Joueur11', 'Inconnu'],
    );
    expect(d.starterIds.first, 'p0');
    expect(OfficialSedanLineupDraft.isManualId(d.starterIds[1]), isTrue);
    expect(d.starterIds[2], 'p1');
    expect(d.unmatchedStarters, isEmpty);
    expect(d.starterLineupNames(squad), ['1 Joueur0', '2 Joueur1', 'Ghost']);
    expect(d.benchIds.first, 'p11');
    expect(OfficialSedanLineupDraft.isManualId(d.benchIds[1]), isTrue);
    expect(d.unmatchedBench, isEmpty);
    expect(d.benchLineupNames(squad), ['12 Joueur11', 'Inconnu']);
  });

  test('joueur hors effectif entre dans le XI et garde son poste', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft();
    expect(
      d.addManualPlayer(name: 'Zorro', number: 4, position: 'DEF'),
      isTrue,
    );
    expect(
      d.addManualPlayer(name: 'Aaron', number: 19, position: 'ATT'),
      isTrue,
    );
    expect(d.xiCount, 2);
    expect(d.starterIds.every(OfficialSedanLineupDraft.isManualId), isTrue);
    expect(d.starterLineupNames(squad), ['4 Zorro', '19 Aaron']);
  });

  test('XI complet : le hors effectif passe sur le banc', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft(
      starterIds: [for (var i = 0; i < 11; i++) 'p$i'],
    );
    expect(d.addManualPlayer(name: 'Diaby', number: 23), isTrue);
    expect(d.benchCount, 1);
    expect(d.benchLineupNames(squad), ['23 Diaby']);
    expect(d.addManualPlayer(name: 'Diaby', number: 23), isFalse);
  });

  test('un inconnu dans les 11 reste titulaire à l’export', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft.fromNames(
      squad: squad,
      starters: [
        'Ghost',
        for (var i = 0; i < 10; i++) '${i + 1} Joueur$i',
      ],
      substitutes: const [],
    );
    expect(d.xiCount, 11);
    expect(d.unmatchedStarters, isEmpty);
    expect(d.starterLineupNames(squad), contains('Ghost'));
  });

  test('relié à l’effectif dès que le nom exact y apparaît', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft();
    d.addManualPlayer(name: 'Diaby', number: 23, position: 'ATT');
    final grown = SedanSquad(
      players: [
        ...squad.players,
        const SedanSquadPlayer(
          id: 'diaby',
          name: 'Diaby',
          number: 23,
          position: 'ATT',
        ),
      ],
    );
    expect(d.resolveUnmatched(grown), isTrue);
    expect(d.starterIds, ['diaby']);
    expect(d.hasManualPlayers, isFalse);
    expect(d.starterLineupNames(grown), ['23 Diaby']);
  });

  test('tap d’un titulaire le retire, second tap d’un banc le retire', () {
    final squad = _squad();
    final d = OfficialSedanLineupDraft(
      starterIds: [for (var i = 0; i < 11; i++) 'p$i'],
      benchIds: ['p12'],
    );
    d.tapPlayer(squad.players[12]);
    expect(d.benchIds, isEmpty);
    d.tapPlayer(squad.players[12]);
    expect(d.benchIds, ['p12']);
  });
}

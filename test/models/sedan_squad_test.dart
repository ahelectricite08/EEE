import 'package:flutter_test/flutter_test.dart';

import 'package:dvcr/models/sedan_squad.dart';

void main() {
  test('SedanSquadPlayer lit photoUrl depuis Firestore', () {
    final p = SedanSquadPlayer.fromMap({
      'id': 'dupont_1',
      'name': 'Dupont',
      'number': 9,
      'position': 'ATT',
      'photoUrl': 'https://example.com/dupont.jpg',
    });
    expect(p.hasPhoto, isTrue);
    expect(p.photoUrl, 'https://example.com/dupont.jpg');
    expect(p.toMap()['photoUrl'], 'https://example.com/dupont.jpg');
  });

  test('SedanSquadTeam doc ids et ancres club', () {
    expect(SedanSquadTeam.r1.firestoreDocId, 'sedan_squad');
    expect(SedanSquadTeam.r2.firestoreDocId, 'sedan_squad_r2');
    expect(SedanSquadTeam.r2.storageFolder, 'sedan_squad_r2');
    expect(SedanSquadTeam.r1.effectifsAnchorUrl, contains('#r1'));
    expect(SedanSquadTeam.r2.effectifsAnchorUrl, contains('#r2'));
  });

  test('SedanSquadPlayer conserve sourceSlug et manual', () {
    final p = SedanSquadPlayer.fromMap({
      'id': 'r1-yanis-maronne',
      'name': 'Yanis Maronne',
      'sourceSlug': 'r1-yanis-maronne',
      'manual': true,
    });
    expect(p.sourceSlug, 'r1-yanis-maronne');
    expect(p.manual, isTrue);
    expect(p.toMap()['manual'], isTrue);
    expect(p.toMap()['sourceSlug'], 'r1-yanis-maronne');
  });

  test('SedanSquadPlayer ignore une photo vide', () {
    final p = SedanSquadPlayer.fromMap({
      'id': 'x',
      'name': 'Sans photo',
      'photoUrl': '  ',
    });
    expect(p.hasPhoto, isFalse);
    expect(p.toMap().containsKey('photoUrl'), isFalse);
  });

  test('matchVoteLabel ignore le côté adverse', () {
    final squad = SedanSquad(players: const [
      SedanSquadPlayer(
        id: 'k',
        name: 'Koffi',
        number: 9,
        photoUrl: 'https://example.com/k.jpg',
      ),
    ]);
    expect(squad.matchVoteLabel('9 Koffi'), isNull);
    expect(squad.matchVoteLabel('9 Koffi', sedanSide: false), isNull);
  });

  test('matchVoteLabel côté Sedan : numéro, nom, photo', () {
    final squad = SedanSquad(players: const [
      SedanSquadPlayer(
        id: 'k',
        name: "N'Dri Koffi",
        number: 9,
        photoUrl: 'https://example.com/k.jpg',
      ),
    ]);
    expect(squad.matchVoteLabel('9 Koffi', sedanSide: true)?.id, 'k');
    expect(squad.matchVoteLabel("N'Dri Koffi", sedanSide: true)?.hasPhoto, isTrue);
    expect(squad.matchVoteLabel('Koffi', sedanSide: true)?.id, 'k');
    expect(
      squad.matchVoteLabel('9 Koffi', sedanSide: true, playerId: 'k')?.photoUrl,
      'https://example.com/k.jpg',
    );
  });

  test('matchVoteLabel : Ngabakoto / Nbadogot / n° → photo effectif', () {
    final squad = SedanSquad(players: const [
      SedanSquadPlayer(
        id: 'r1-yeni-ngbakoto',
        name: 'Yeni Ngbakoto',
        number: 23,
        photoUrl: 'https://cdn.example/ngbakoto.webp',
      ),
      SedanSquadPlayer(
        id: 'phil',
        name: 'Romain Philippoteaux',
        role: SedanSquadRole.coach,
        photoUrl: 'https://cdn.example/coach.jpg',
      ),
    ]);
    expect(
      squad.matchVoteLabel('23 Yeni Ngbakoto', sedanSide: true)?.hasPhoto,
      isTrue,
    );
    expect(
      squad.matchVoteLabel('Ngabakoto', sedanSide: true)?.id,
      'r1-yeni-ngbakoto',
    );
    expect(
      squad.matchVoteLabel('Y Nbadogot', sedanSide: true)?.photoUrl,
      'https://cdn.example/ngbakoto.webp',
    );
    expect(
      squad.faceForVoteLabel('Romain Philippoteaux').hasPhoto,
      isTrue,
    );
    expect(
      squad.faceForVoteLabel('Romain Philippoteaux').isCoach,
      isTrue,
    );
  });

  test('matchLineupLabel : nom seul, accents, apostrophe', () {
    final squad = SedanSquad(players: const [
      SedanSquadPlayer(id: 'd', name: 'Jean Dupont', number: 9),
      SedanSquadPlayer(id: 'n', name: "N'Goma", number: 8),
      SedanSquadPlayer(id: 'h', name: 'Hémery', number: 7),
    ]);
    expect(squad.matchLineupLabel('Dupont')?.id, 'd');
    expect(squad.matchLineupLabel('9 Dupont')?.id, 'd');
    expect(squad.matchLineupLabel('Ngoma')?.id, 'n');
    expect(squad.matchLineupLabel('Hemery')?.id, 'h');
    expect(squad.matchLineupLabel('Dupond')?.id, 'd');
  });

  test('faceForVoteLabel repli numéro sans photo', () {
    final p = SedanSquad.empty.faceForVoteLabel('9 Dupont');
    expect(p.hasPhoto, isFalse);
    expect(p.number, 9);
    expect(p.name, 'Dupont');
  });

  test('SedanSquadPlayer role coach + groupe Staff technique', () {
    final coach = SedanSquadPlayer.fromMap({
      'id': 'phil',
      'name': 'Romain Philippoteaux',
      'role': 'coach',
      'position': 'Entraîneur principal',
      'photoUrl': 'https://example.com/c.jpg',
    });
    expect(coach.isCoach, isTrue);
    expect(coach.toMap()['role'], 'coach');

    final squad = SedanSquad(players: [
      const SedanSquadPlayer(id: 'k', name: 'Koffi', number: 9, position: 'ATT'),
      coach,
    ]);
    final groups = squad.groupedByPosition();
    expect(groups.map((g) => g.$1).toList(), ['Attaquants', 'Staff technique']);
    expect(squad.coaches.single.id, 'phil');
  });

  test('position Entraîneur sans role explicite → coach', () {
    final p = SedanSquadPlayer.fromMap({
      'id': 'c1',
      'name': 'Coach Test',
      'position': 'Entraîneur',
    });
    expect(p.isCoach, isTrue);
  });
}

import 'dart:math';

import 'package:dvcr/screens/previews/pack_stade_tcg_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('tcgPackWindowOpen', () {
    final kickoff = DateTime(2026, 3, 15, 18, 0);

    test('closed before H-1h30', () {
      expect(
        tcgPackWindowOpen(
          kickoff: kickoff,
          now: DateTime(2026, 3, 15, 16, 0),
        ),
        isFalse,
      );
    });

    test('open at H-1h30', () {
      expect(
        tcgPackWindowOpen(
          kickoff: kickoff,
          now: DateTime(2026, 3, 15, 16, 30),
        ),
        isTrue,
      );
    });

    test('open until H+2h', () {
      expect(
        tcgPackWindowOpen(
          kickoff: kickoff,
          now: DateTime(2026, 3, 15, 20, 0),
        ),
        isTrue,
      );
      expect(
        tcgPackWindowOpen(
          kickoff: kickoff,
          now: DateTime(2026, 3, 15, 20, 1),
        ),
        isFalse,
      );
    });
  });

  group('TcgDropEngine', () {
    test('hard pity forces rare+ within pack', () {
      final engine = TcgDropEngine(Random(1));
      var state = TcgPlayerState.fresh().copyWith(
        packsSinceRare: TcgDropEngine.hardPityAt - 1,
      );
      final opened = engine.openPack(state: state, matchId: 'm1');
      expect(
        opened.result.pulls.any(
          (p) => p.def.rarity.index >= TcgRarity.rare.index,
        ),
        isTrue,
      );
      expect(opened.result.hardPityUsed, isTrue);
      expect(opened.state.packsSinceRare, 0);
    });

    test('duplicate grants dust, new card does not', () {
      final engine = TcgDropEngine(Random(42));
      var state = TcgPlayerState.fresh();
      // Own entire catalog so every pull is duplicate.
      final owned = {
        for (final c in tcgCatalog)
          c.id: TcgOwnedCard(id: c.id, obtainedAt: DateTime(2026, 1, 1)),
      };
      state = state.copyWith(owned: owned);
      final opened = engine.openPack(state: state, matchId: 'm2');
      expect(opened.result.dustGained, greaterThan(0));
      expect(opened.result.pulls.every((p) => !p.isNew), isTrue);
      expect(opened.state.dust, opened.result.dustGained);
    });

    test('one pack per match id', () {
      final engine = TcgDropEngine(Random(7));
      final first = engine.openPack(
        state: TcgPlayerState.fresh(),
        matchId: 'home_42',
      );
      expect(
        () => engine.openPack(state: first.state, matchId: 'home_42'),
        throwsA(isA<StateError>()),
      );
    });

    test('craft spends dust and unlocks missing card', () {
      final engine = TcgDropEngine(Random(3));
      final target = tcgCatalog.firstWhere((c) => c.rarity == TcgRarity.common);
      var state = TcgPlayerState.fresh().copyWith(dust: target.rarity.craftCost);
      state = engine.craft(state: state, cardId: target.id);
      expect(state.owns(target.id), isTrue);
      expect(state.dust, 0);
    });
  });
}

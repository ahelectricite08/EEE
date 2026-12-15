import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/fff_season_config.dart';
import '../models/season_palmares.dart';
import '../models/sedan_squad.dart';
import 'match_service.dart';
import 'sedan_squad_service.dart';

/// Palmarès HDM / notes / buteurs : `matches` + `matches_r2`, filtré par scope.
class SeasonPalmaresService {
  SeasonPalmaresService._();

  static final _col = FirebaseFirestore.instance.collection('matches');
  static final _colR2 = FirebaseFirestore.instance.collection('matches_r2');

  static String currentSeasonLabel([DateTime? at]) =>
      FffSeasonConfig.frenchFootballSeasonLabel(at);

  static Stream<SeasonPalmares> watchCurrentSeason({
    SeasonRecapScope scope = SeasonRecapScope.r1,
    DateTime? at,
  }) {
    final season = currentSeasonLabel(at);
    final years = FffSeasonConfig.parseSeasonYears(season);
    if (years == null) {
      return Stream.value(_empty(season, scope));
    }

    final start = DateTime(years.$1, 7, 1);
    final end = DateTime(years.$2, 7, 1);

    late StreamController<SeasonPalmares> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub1;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub2;
    StreamSubscription<SedanSquad>? subSquad;
    QuerySnapshot<Map<String, dynamic>>? snapR1;
    QuerySnapshot<Map<String, dynamic>>? snapR2;
    var squad = SedanSquad.empty;
    // Portraits : effectif R2 pour le récap réserve, sinon R1 (R1 + coupes).
    final squadTeam =
        scope == SeasonRecapScope.r2 ? SedanSquadTeam.r2 : SedanSquadTeam.r1;

    void emit() {
      if (controller.isClosed) return;
      if (snapR1 == null || snapR2 == null) return;
      final docs = <SeasonPalmaresMatchDoc>[
        ..._docsFrom(snapR1, fromR2: false),
        ..._docsFrom(snapR2, fromR2: true),
      ];
      controller.add(
        SeasonPalmares.fromMatchDocs(
          seasonLabel: season,
          scope: scope,
          docs: docs,
          squad: squad,
        ),
      );
    }

    controller = StreamController<SeasonPalmares>.broadcast(
      onListen: () {
        sub1 ??= _col
            .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
            .where('date', isLessThan: Timestamp.fromDate(end))
            .orderBy('date', descending: true)
            .snapshots()
            .listen(
          (snap) {
            snapR1 = snap;
            emit();
          },
          onError: controller.addError,
        );
        sub2 ??= _colR2
            .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
            .where('date', isLessThan: Timestamp.fromDate(end))
            .orderBy('date', descending: true)
            .snapshots()
            .listen(
          (snap) {
            snapR2 = snap;
            emit();
          },
          onError: controller.addError,
        );
        subSquad ??= SedanSquadService.watch(squadTeam).listen(
          (next) {
            squad = next;
            emit();
          },
          onError: (_) {},
        );
      },
      onCancel: () async {
        await sub1?.cancel();
        await sub2?.cancel();
        await subSquad?.cancel();
        sub1 = null;
        sub2 = null;
        subSquad = null;
        snapR1 = null;
        snapR2 = null;
        squad = SedanSquad.empty;
      },
    );

    return controller.stream;
  }

  static SeasonPalmares _empty(String season, SeasonRecapScope scope) =>
      SeasonPalmares(
        seasonLabel: season,
        scope: scope,
        averageNote: null,
        ratedMatchCount: 0,
        hdm: const [],
        noteHistory: const [],
      );

  static List<SeasonPalmaresMatchDoc> _docsFrom(
    QuerySnapshot<Map<String, dynamic>>? snap, {
    required bool fromR2,
  }) {
    if (snap == null) return const [];
    final docs = MatchService.dedupeMatchDocuments(
      snap.docs,
      preferManualInDuplicates: true,
      dateDescending: true,
    );
    return [
      for (final d in docs)
        SeasonPalmaresMatchDoc(
          id: d.id,
          data: d.data(),
          fromR2: fromR2,
        ),
    ];
  }
}

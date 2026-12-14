import 'package:dvcr/features/home/domain/home_shelf.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/models/video_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

VideoModel _v(
  String id, {
  String title = 'Vidéo',
  String category = 'matchday',
  int daysAgo = 0,
  bool hidden = false,
  bool isShort = false,
  bool pinned = false,
  String duration = '08:00',
}) =>
    VideoModel(
      id: id,
      title: title,
      youtubeId: id,
      duration: duration,
      date: DateTime.utc(2026, 12, 13).subtract(Duration(days: daysAgo)),
      category: category,
      hidden: hidden,
      isShort: isShort,
      pinned: pinned,
    );

void main() {
  group('homeVideoTag', () {
    test('playlist seule', () {
      expect(homeVideoTag(category: 'resume', title: 'Sedan 2-0 Reims'),
          'RÉSUMÉ');
      expect(homeVideoTag(category: 'podcast', title: 'Le Mag #12'),
          'ÉMISSION');
      expect(homeVideoTag(category: 'matchday', title: 'Avant Châlons'),
          'JOUR DE MATCH');
      expect(homeVideoTag(category: 'DVCR TV', title: 'Bonne année'),
          'DVCR TV');
      expect(homeVideoTag(category: '', title: ''), 'DVCR TV');
    });

    test('le titre prime sur la playlist', () {
      expect(
        homeVideoTag(
          category: 'matchday',
          title: 'Interview du coach après Sedan – Épinal',
        ),
        'INTERVIEW',
      );
      expect(
        homeVideoTag(category: 'matchday', title: 'RÉSUMÉ | CSSA 3-1 Romans'),
        'RÉSUMÉ',
      );
      expect(
        homeVideoTag(category: 'resume', title: 'La réaction de Diallo'),
        'INTERVIEW',
      );
      expect(
        homeVideoTag(category: 'matchday', title: 'Dans les coulisses du DVCR'),
        'COULISSES',
      );
      expect(
        homeVideoTag(category: 'matchday', title: 'Le débrief de l’émission'),
        'ÉMISSION',
      );
    });

    test('accents et casse ignorés', () {
      expect(homeVideoTag(category: 'RESUME', title: 'x'), 'RÉSUMÉ');
      expect(homeVideoTag(category: 'Émissions', title: 'x'), 'ÉMISSION');
      expect(homeVideoTag(category: 'x', title: 'ITW : Martin'), 'INTERVIEW');
    });
  });

  group('homeShelfVideos', () {
    test('retire Shorts, masquées, doublons ; épinglées puis récentes', () {
      final out = homeShelfVideos([
        _v('a', daysAgo: 3),
        _v('b', daysAgo: 1),
        _v('a', daysAgo: 0, category: 'resume'),
        _v('short', isShort: true),
        _v('tiny', duration: '0:45'),
        _v('hidden', hidden: true),
        _v('pin', daysAgo: 20, pinned: true),
        _v('', daysAgo: 0),
      ]);
      expect(out.map((v) => v.id), ['pin', 'b', 'a']);
      expect(out.last.daysAgoFrom(DateTime.utc(2026, 12, 13)), 3);
    });

    test('limite', () {
      final out = homeShelfVideos(
        [for (var i = 0; i < 10; i++) _v('v$i', daysAgo: i)],
        limit: 4,
      );
      expect(out.map((v) => v.id), ['v0', 'v1', 'v2', 'v3']);
    });
  });

  group('buildHomeUnivers', () {
    test('adhésion en tête quand affichée, réseaux + classement toujours', () {
      expect(
        buildHomeUnivers(showAdhesion: true, showPodcast: true),
        [
          HomeUniversEntry.adhesion,
          HomeUniversEntry.podcast,
          HomeUniversEntry.reseaux,
          HomeUniversEntry.classement,
        ],
      );
      expect(
        buildHomeUnivers(showAdhesion: false, showPodcast: false),
        [HomeUniversEntry.reseaux, HomeUniversEntry.classement],
      );
    });
  });

  group('HomeShelfPager', () {
    setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

    testWidgets('une seule page construite, points pour changer', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 170,
              height: 212,
              child: HomeShelfPager(
                itemCount: 3,
                itemBuilder: (_, i) => Text('page $i'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('page 0'), findsOneWidget);
      expect(find.text('page 1'), findsNothing);
      expect(find.bySemanticsLabel('Page 3 sur 3'), findsOneWidget);

      await t.tap(find.bySemanticsLabel('Page 3 sur 3'));
      await t.pumpAndSettle();
      expect(find.text('page 2'), findsOneWidget);
      expect(find.text('page 0'), findsNothing);

      await t.fling(find.text('page 2'), const Offset(-200, 0), 1000);
      await t.pumpAndSettle();
      expect(find.text('page 0'), findsOneWidget, reason: 'boucle');
    });

    group('défilement auto', () {
      const step = Duration(seconds: 5);
      const ms = Duration(milliseconds: 1);

      Widget pager({
        bool auto = true,
        Duration phase = Duration.zero,
        double top = 0,
      }) =>
          MaterialApp(
            home: Stack(
              children: [
                Positioned(
                  top: top,
                  left: 0,
                  width: 170,
                  height: 212,
                  child: HomeShelfPager(
                    itemCount: 3,
                    autoAdvance: auto,
                    phase: phase,
                    itemBuilder: (_, i) => Text('page $i'),
                  ),
                ),
              ],
            ),
          );

      /// Laisse finir la transition puis lit la page affichée.
      Future<void> expectPage(WidgetTester t, int i) async {
        await t.pump(HomeShelfPager.transition);
        expect(find.text('page $i', skipOffstage: false), findsOneWidget);
      }

      testWidgets('toutes les 5 s, 600 ms, en boucle (actif par défaut)',
          (t) async {
        expect(HomeShelfPager.transition, const Duration(milliseconds: 600));
        await t.pumpWidget(pager());
        await t.pump(step - ms);
        expect(find.text('page 1'), findsNothing);
        await t.pump(ms);
        await expectPage(t, 1);
        await t.pump(step - HomeShelfPager.transition);
        await expectPage(t, 2);
        await t.pump(step - HomeShelfPager.transition);
        await expectPage(t, 0);
      });

      testWidgets('désactivé : reste sur la première page', (t) async {
        await t.pumpWidget(pager(auto: false));
        await t.pump(step * 3);
        await expectPage(t, 0);
      });

      testWidgets('décalage : la tuile voisine bascule 2,5 s plus tard',
          (t) async {
        await t.pumpWidget(
          pager(phase: const Duration(milliseconds: 2500)),
        );
        await t.pump(step);
        await expectPage(t, 0);
        await t.pump(const Duration(milliseconds: 2500));
        await expectPage(t, 1);
      });

      testWidgets('pause tant que le doigt est posé, reprise ensuite',
          (t) async {
        await t.pumpWidget(pager());
        await t.pump(const Duration(seconds: 3));
        final g = await t.startGesture(t.getCenter(find.text('page 0')));
        await t.pump(step * 3);
        await expectPage(t, 0);

        await g.up();
        await t.pump(step - HomeShelfPager.transition - ms);
        await expectPage(t, 0);
        await t.pump(ms);
        await expectPage(t, 1);
      });

      testWidgets('pause quand l’app passe en arrière-plan', (t) async {
        await t.pumpWidget(pager());
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await t.pump(step * 3);
        await expectPage(t, 0);

        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await t.pump(step);
        await expectPage(t, 1);
      });

      testWidgets('hors écran : ne bascule pas', (t) async {
        await t.pumpWidget(pager(top: 2000));
        await t.pump(step * 3);
        await expectPage(t, 0);
      });
    });

    testWidgets('page unique : pas de points', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 170,
            height: 212,
            child: HomeShelfPager(
              itemCount: 1,
              itemBuilder: (_, i) => Text('page $i'),
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Page 1 sur 1'), findsNothing);
    });
  });
}

extension on VideoModel {
  int daysAgoFrom(DateTime now) => now.difference(date).inDays;
}

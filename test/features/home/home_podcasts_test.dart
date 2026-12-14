import 'package:dvcr/features/home/domain/home_podcasts.dart';
import 'package:dvcr/features/home/presentation/screens/home_podcasts_page.dart';
import 'package:dvcr/services/podcast_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

PodcastEpisode _ep(String title, DateTime date, {String dur = '58:03'}) =>
    PodcastEpisode(
      title: title,
      duration: dur,
      pubDate: date,
      mp3Url: 'https://x/$title.mp3',
      imageUrl: 'https://i1.sndcdn.com/artworks-abc-t3000x3000.jpg',
    );

String _rss(int n) {
  final items = StringBuffer();
  for (var i = 0; i < n; i++) {
    final day = (i % 27) + 1;
    items.write('''
<item>
  <title><![CDATA[Épisode $i]]></title>
  <pubDate>Mon, ${day.toString().padLeft(2, '0')} Nov 2026 18:00:00 +0000</pubDate>
  <itunes:duration>00:4$i:00</itunes:duration>
  ${i == 0 ? '<itunes:image href="https://img/ep0-t3000x3000.jpg"/>' : ''}
  <enclosure type="audio/mpeg" url="https://x/ep$i.mp3" length="1"/>
</item>''');
  }
  return '<rss><channel><title>DVCR</title>'
      '<itunes:image href="https://img/show-t3000x3000.jpg"/>'
      '$items</channel></rss>';
}

void main() {
  group('PodcastController.parseRss', () {
    test('garde tous les épisodes (plus que les 8 du rail)', () {
      final eps = PodcastController.parseRss(_rss(20));
      expect(eps, hasLength(20));
      expect(eps.first.title, 'Épisode 0');
      expect(eps[3].pubDate, DateTime(2026, 11, 4));
    });

    test('pochette d’épisode, sinon celle de l’émission', () {
      final eps = PodcastController.parseRss(_rss(2));
      expect(eps[0].imageUrl, 'https://img/ep0-t3000x3000.jpg');
      expect(eps[1].imageUrl, 'https://img/show-t3000x3000.jpg');
    });

    test('plafond', () {
      expect(PodcastController.parseRss(_rss(20), limit: 5), hasLength(5));
    });
  });

  group('buildHomePodcastRows', () {
    final eps = [
      _ep('Vieux', DateTime(2026, 9, 2)),
      _ep('Récent', DateTime(2026, 12, 10)),
      _ep('Milieu A', DateTime(2026, 11, 1)),
      _ep('Milieu B', DateTime(2026, 11, 1)),
    ];

    test('plus récents d’abord, index source conservé', () {
      final rows = buildHomePodcastRows(eps);
      expect(rows.map((r) => r.title), ['Récent', 'Milieu A', 'Milieu B', 'Vieux']);
      expect(rows.map((r) => r.sourceIndex), [1, 2, 3, 0]);
    });

    test('ligne en cours marquée', () {
      final rows =
          buildHomePodcastRows(eps, currentIndex: 2, isPlaying: true);
      final cur = rows.where((r) => r.isCurrent).single;
      expect(cur.title, 'Milieu A');
      expect(cur.isPlaying, isTrue);
      expect(rows.where((r) => r.isPlaying), hasLength(1));
    });

    test('date, durée, vignette 300 px', () {
      final r = buildHomePodcastRows([eps[1]]).single;
      expect(r.dateLabel, '10/12/2026');
      expect(r.durationLabel, '58 min');
      expect(r.thumbUrl, 'https://i1.sndcdn.com/artworks-abc-t300x300.jpg');
      expect(r.tag, 'ÉPISODE');
    });
  });

  test('formatPodcastDuration', () {
    expect(formatPodcastDuration('01:04:12'), '1 h 04');
    expect(formatPodcastDuration('47:40'), '48 min');
    expect(formatPodcastDuration('3540'), '59 min');
    expect(formatPodcastDuration(''), '');
    expect(formatPodcastDuration('abc'), '');
  });

  test('podcastEpisodeTag', () {
    expect(podcastEpisodeTag('Dudule Quiz spécial Noël'), 'DUDULE QUIZ');
    expect(podcastEpisodeTag('Le débrief de Sedan – Épinal'), 'DÉBRIEF');
    expect(podcastEpisodeTag('Chronique : le Dugauguez'), 'CHRONIQUE');
    expect(podcastEpisodeTag('Épisode 12'), 'ÉPISODE');
  });

  group('HomePodcastsView', () {
    setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

    testWidgets('liste, tap, fermeture, état vide', (t) async {
      HomePodcastRow? tapped;
      var closed = false;
      final rows = buildHomePodcastRows([
        PodcastEpisode(
          title: 'Dudule Quiz',
          duration: '58:00',
          pubDate: DateTime(2026, 12, 10),
          mp3Url: 'a',
        ),
        PodcastEpisode(
          title: 'Épisode 11',
          duration: '',
          pubDate: DateTime(2026, 12, 3),
          mp3Url: 'b',
        ),
      ], currentIndex: 1, isPlaying: true);

      await t.pumpWidget(
        MaterialApp(
          home: HomePodcastsView(
            rows: rows,
            currentProgress: 0.4,
            onClose: () => closed = true,
            onRefresh: () async {},
            onTapRow: (r) => tapped = r,
          ),
        ),
      );
      expect(find.text('NOS PODCASTS'), findsOneWidget);
      expect(find.text('DUDULE QUIZ'), findsOneWidget);
      expect(find.text('EN COURS'), findsOneWidget);
      expect(find.text('10/12/2026  ·  58 min'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);

      await t.tap(find.text('Dudule Quiz'));
      expect(tapped?.sourceIndex, 0);
      await t.tap(find.byTooltip('Fermer'));
      expect(closed, isTrue);

      await t.pumpWidget(
        MaterialApp(
          home: HomePodcastsView(
            rows: const [],
            onClose: () {},
            onRefresh: () async {},
            onTapRow: (_) {},
          ),
        ),
      );
      expect(find.text('Aucun épisode pour le moment'), findsOneWidget);
      expect(find.text('ÉDITER'), findsNothing);
    });

    testWidgets('admin : rendez-vous et bouton ÉDITER', (t) async {
      var edits = 0;
      await t.pumpWidget(
        MaterialApp(
          home: HomePodcastsView(
            rows: const [],
            onClose: () {},
            onRefresh: () async {},
            onTapRow: (_) {},
            subtitle: 'Prochain rendez-vous le 18 déc. 2026 · 20h30',
            onEditRendezVous: () => edits++,
          ),
        ),
      );
      expect(
        find.text('Prochain rendez-vous le 18 déc. 2026 · 20h30'),
        findsOneWidget,
      );
      await t.tap(find.text('ÉDITER'));
      expect(edits, 1);
    });
  });
}

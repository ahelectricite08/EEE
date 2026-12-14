import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/presentation/widgets/home_match_sheet_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CalendarEvent _event({
  String category = 'emission',
  String? imageUrl,
}) =>
    CalendarEvent(
      id: 'e1',
      title: 'Le Débrief',
      category: category,
      startsAt: DateTime(2026, 12, 17, 20),
      imageUrl: imageUrl,
    );

void main() {
  group('couverture par défaut Émission', () {
    test('émission sans image → photo Débrief', () {
      expect(calendarEventShowsEmissionDefaultCover(_event()), isTrue);
      expect(
        calendarEventShowsEmissionDefaultCover(_event(category: 'Émission')),
        isTrue,
      );
      expect(
        calendarEventShowsEmissionDefaultCover(_event(imageUrl: '   ')),
        isTrue,
      );
    });

    test('URL custom ou autre catégorie → pas de remplacement', () {
      expect(
        calendarEventShowsEmissionDefaultCover(
          _event(imageUrl: 'https://cdn.example/cover.jpg'),
        ),
        isFalse,
      );
      expect(
        calendarEventShowsEmissionDefaultCover(_event(category: 'dvcr_fc')),
        isFalse,
      );
      expect(
        calendarEventShowsEmissionDefaultCover(_event(category: 'coupe')),
        isFalse,
      );
    });
  });

  testWidgets('feuille : bandeau 16:9 Débrief si émission sans URL',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: HomeEventSheetDetails(event: _event())),
    ));
    await tester.pump();

    final images = tester.widgetList<Image>(find.byType(Image));
    expect(images, hasLength(1));
    var provider = images.single.image;
    if (provider is ResizeImage) provider = provider.imageProvider;
    expect(provider, isA<AssetImage>());
    expect(
      (provider as AssetImage).assetName,
      kEmissionDefaultCoverAsset,
    );
    final ratio = tester.widget<AspectRatio>(find.byType(AspectRatio));
    expect(ratio.aspectRatio, 16 / 9);
  });

  testWidgets('une image déjà fournie reste affichée', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeEventSheetDetails(
          event: _event(imageUrl: 'https://cdn.example/cover.jpg'),
          image: const ColoredBox(
            key: Key('custom-cover'),
            color: Color(0xFF112233),
            child: SizedBox.expand(),
          ),
        ),
      ),
    ));

    expect(find.byType(Image), findsNothing);
    expect(find.byKey(const Key('custom-cover')), findsOneWidget);
  });

  testWidgets('DVCR FC sans image : pas de bandeau', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HomeEventSheetDetails(event: _event(category: 'dvcr_fc')),
      ),
    ));

    expect(find.byType(Image), findsNothing);
    expect(find.byType(AspectRatio), findsNothing);
  });
}

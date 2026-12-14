import 'package:dvcr/models/match_model.dart';
import 'package:dvcr/utils/stadium_maps_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MatchModel _match({
  String team1 = 'Valence FC',
  String team2 = 'Épernay',
  String? lieu,
  String? ville,
  String? adresse,
}) {
  return MatchModel(
    id: 'm1',
    team1: team1,
    team2: team2,
    date: DateTime(2027, 1, 16, 17, 30),
    competition: 'Régional 1',
    status: MatchStatus.upcoming,
    lieu: lieu,
    ville: ville,
    adresse: adresse,
  );
}

void main() {
  const query = 'Stade Louis Dugauguez, Sedan';

  test('Android : Google Maps en geo:, repli https', () {
    final uris = StadiumMapsLauncher.launchUris(
      StadiumMapsApp.googleMaps,
      query,
      platform: StadiumMapsPlatform.android,
    );
    expect(uris.first.scheme, 'geo');
    expect(uris.first.queryParameters['q'], query);
    expect(uris.last.scheme, 'https');
    expect(uris.last.host, 'www.google.com');
    expect(uris.last.queryParameters['query'], query);
  });

  test('iOS : Apple Plans en maps:, Google en comgooglemaps:', () {
    final apple = StadiumMapsLauncher.launchUris(
      StadiumMapsApp.appleMaps,
      query,
      platform: StadiumMapsPlatform.ios,
    );
    expect(apple.first.scheme, 'maps');
    expect(apple.first.queryParameters['q'], query);
    expect(apple.last.host, 'maps.apple.com');

    final google = StadiumMapsLauncher.launchUris(
      StadiumMapsApp.googleMaps,
      query,
      platform: StadiumMapsPlatform.ios,
    );
    expect(google.first.scheme, 'comgooglemaps');
    expect(google.first.queryParameters['q'], query);
  });

  test('Waze : navigation native puis https', () {
    final uris = StadiumMapsLauncher.launchUris(
      StadiumMapsApp.waze,
      query,
      platform: StadiumMapsPlatform.android,
    );
    expect(uris.first.scheme, 'waze');
    expect(uris.first.queryParameters['q'], query);
    expect(uris.first.queryParameters['navigate'], 'yes');
    expect(uris.last.scheme, 'https');
    expect(uris.last.host, 'waze.com');
  });

  test('sans adresse, lieu ni domicile Sedan → pas d’itinéraire', () {
    expect(StadiumMapsLauncher.resolveQuery(_match()), isNull);
    expect(StadiumMapsLauncher.canNavigate(_match()), isFalse);
  });

  test('adresse admin prioritaire', () {
    expect(
      StadiumMapsLauncher.resolveQuery(
        _match(adresse: '12 rue du Stade, 08200 Sedan', lieu: 'Autre'),
      ),
      '12 rue du Stade, 08200 Sedan',
    );
  });

  testWidgets('sans adresse, Y aller affiche le snackbar', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  StadiumMapsLauncher.showPicker(context, _match()),
              child: const Text('Y aller'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Y aller'));
    await tester.pump();
    expect(find.text(StadiumMapsLauncher.noAddressMessage), findsOneWidget);
  });
}

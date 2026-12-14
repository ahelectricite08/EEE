// Aperçu onglet Profil.
//
//   flutter test test/screens/profile/profil_v2_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit docs/mockups/profil_v2/01_profil.png et 02_profil_sections.png.
// Ignoré sans le define (CI inchangée).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/models/user_role.dart';
import 'package:dvcr/screens/profile/profile_hub_view.dart';
import 'package:dvcr/screens/profile/profile_palette.dart';
import 'package:dvcr/screens/profile/profile_shell_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _outDir = 'docs/mockups/profil_v2';
const _size = Size(390, 844);
const _dpr = 3.0;
const _topInset = 47.0;
const _bottomInset = 34.0;

final List<Map<String, dynamic>> _levels = [
  {'level': 1, 'name': 'Recrue', 'xpRequired': 0},
  {'level': 2, 'name': 'Fan', 'xpRequired': 150},
  {'level': 3, 'name': 'Supporter', 'xpRequired': 400},
  {'level': 4, 'name': 'Ultra', 'xpRequired': 900},
  {'level': 5, 'name': 'Capitaine', 'xpRequired': 1800},
];

Future<ByteData> _fileBytes(String path) async {
  final bytes = await File(path).readAsBytes();
  return ByteData.view(Uint8List.fromList(bytes).buffer);
}

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(_fileBytes(f));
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
  await family('BarlowCondensed', [
    for (final w in barlow) 'google_fonts/BarlowCondensed-$w.ttf',
  ]);

  final exeDir = File(Platform.resolvedExecutable).parent;
  final candidates = [
    if (Platform.environment['FLUTTER_ROOT'] != null)
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    '${exeDir.parent.parent.path}/material_fonts/MaterialIcons-Regular.otf',
  ];
  for (final c in candidates) {
    if (File(c).existsSync()) {
      await family('MaterialIcons', [c]);
      break;
    }
  }
}

Future<void> _shoot(WidgetTester tester, String name, Widget child) async {
  final key = GlobalKey();
  tester.view.physicalSize = _size * _dpr;
  tester.view.devicePixelRatio = _dpr;
  tester.view.padding = const FakeViewPadding(
    top: _topInset * _dpr,
    bottom: _bottomInset * _dpr,
  );
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: RepaintBoundary(
        key: key,
        child: Material(
          color: profileBg,
          child: SizedBox.fromSize(
            size: _size,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: double.infinity,
                child: SizedBox.fromSize(size: _size, child: child),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.runAsync(() async {
    await GoogleFonts.pendingFonts()
        .timeout(const Duration(seconds: 10), onTimeout: () => const []);
    for (final el in find.byType(Image).evaluate()) {
      await precacheImage((el.widget as Image).image, el)
          .timeout(const Duration(seconds: 10), onTimeout: () {});
    }
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));

  debugPrint('[preview] $name: rendu');
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _dpr);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_outDir/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
  });
}

Widget _profil({ScrollController? scrollController}) {
  return ProfileHubView(
    scrollController: scrollController,
    onBack: () {},
    name: 'Axel Martin',
    initials: 'AM',
    roles: const {UserRole.supporter, UserRole.admin},
    adherent: true,
    xp: 1240,
    xpLevels: _levels,
    onAvatar: () {},
    onFavorites: () {},
    onAccount: () {},
    onNotifications: () {},
    favoriteTeamLabel: 'CS Sedan',
    onFavoriteTeam: () {},
    favoriteExtra: ProfileActionRow(
      icon: Icons.event_available_rounded,
      title: 'Ajouter la saison au calendrier',
      subtitle: 'Sur le calendrier de ton téléphone',
      onTap: () {},
    ),
    onAdhesion: () {},
    onHelp: () {},
    staffTitle: 'Admin',
    adminSubtitle: 'Toutes les pages, membres, réglages.',
    onAdmin: () {},
    benevoleSubtitle: 'Dispos, documents PDF et planning.',
    onBenevole: () {},
    onLogout: () {},
  );
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('aperçus profil v2', (tester) async {
    await tester.runAsync(_loadFonts);

    await _shoot(tester, '01_profil', _profil());

    final scroll = ScrollController(initialScrollOffset: 600);
    addTearDown(scroll.dispose);
    await _shoot(
      tester,
      '02_profil_sections',
      _profil(scrollController: scroll),
    );
  }, skip: !_enabled);
}

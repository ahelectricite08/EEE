// Aperçus inscription / connexion / invité.
//
//   flutter test test/features/auth/auth_v2_preview_test.dart --dart-define=DVCR_MOCKUPS=true
//
// Écrit dans docs/mockups/auth_v2/. Ignoré sans le define (CI inchangée).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dvcr/features/auth/presentation/widgets/auth_canvas.dart';
import 'package:dvcr/features/auth/presentation/widgets/auth_login_form_body.dart';
import 'package:dvcr/features/auth/presentation/widgets/auth_palette.dart';
import 'package:dvcr/features/auth/presentation/widgets/auth_register_form_body.dart';
import 'package:dvcr/features/auth/presentation/widgets/guest_connect_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

const _enabled = bool.fromEnvironment('DVCR_MOCKUPS');
const _outDir = 'docs/mockups/auth_v2';
const _size = Size(390, 844);
const _dpr = 3.0;
const _topInset = 47.0;
const _bottomInset = 34.0;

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
          color: AuthPalette.bg,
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

class _InscriptionPreview extends StatefulWidget {
  const _InscriptionPreview();

  @override
  State<_InscriptionPreview> createState() => _InscriptionPreviewState();
}

class _InscriptionPreviewState extends State<_InscriptionPreview> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _referral = TextEditingController();

  @override
  void dispose() {
    _first.dispose();
    _last.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _referral.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthCanvas(
      title: 'INSCRIPTION',
      subtitle: 'Pronos, tribune, direct et calendrier. C’est gratuit.',
      onBack: () {},
      child: AuthRegisterFormBody(
        formKey: _form,
        firstName: _first,
        lastName: _last,
        email: _email,
        password: _password,
        confirm: _confirm,
        referral: _referral,
        showPassword: false,
        showConfirm: false,
        loading: false,
        error: null,
        onTogglePassword: () {},
        onToggleConfirm: () {},
        onSubmit: () {},
        onGoLogin: () {},
        onBrowseAsGuest: () {},
      ),
    );
  }
}

class _ConnexionPreview extends StatefulWidget {
  const _ConnexionPreview();

  @override
  State<_ConnexionPreview> createState() => _ConnexionPreviewState();
}

class _ConnexionPreviewState extends State<_ConnexionPreview> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AuthCanvas(
      title: 'CONNEXION',
      subtitle: 'Retrouve tes pronos, la tribune et le calendrier.',
      onBack: () {},
      child: AuthLoginFormBody(
        formKey: _form,
        email: _email,
        password: _password,
        showPassword: false,
        loading: false,
        error: null,
        resetSent: false,
        onTogglePassword: () {},
        onSubmit: () {},
        onResetPassword: () {},
        onGoRegister: () {},
        onBrowseAsGuest: () {},
      ),
    );
  }
}

void _noop() {}

class _GuestAccueilPreview extends StatelessWidget {
  const _GuestAccueilPreview();

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const AuthAtmosphere(child: SizedBox.expand()),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AuthCrestMark(size: 42),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DRAPEAU VERT CARTON ROUGE',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: AuthPalette.greenBright,
                            ),
                          ),
                          Text(
                            'LES ACTUS',
                            style: GoogleFonts.barlowCondensed(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              height: 0.95,
                              color: AuthPalette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.account_circle_outlined,
                      color: AuthPalette.ink,
                      size: 26,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Lecture libre — le reste du club demande un compte.',
                  style: GoogleFonts.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: AuthPalette.muted,
                  ),
                ),
                const SizedBox(height: 14),
                const _Teaser(
                  kicker: 'AVANT-MATCH',
                  title: 'Sedan reçoit Épinal samedi',
                ),
                const SizedBox(height: 10),
                const _Teaser(
                  kicker: 'COULISSES',
                  title: 'Dans le vestiaire après la Coupe',
                ),
              ],
            ),
          ),
        ),
        const ColoredBox(color: Color(0x590A1C18)),
        const Align(
          alignment: Alignment.bottomCenter,
          child: ClipRRect(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            child: GuestConnectCard(
              showHandle: true,
              kicker: 'ACCUEIL',
              title: 'Connecte-toi',
              body:
                  'Le fil du club — match du jour, émissions et vidéos — est réservé aux membres.',
              primaryLabel: 'CRÉER UN COMPTE',
              onPrimary: _noop,
              secondaryLabel: 'SE CONNECTER',
              onSecondary: _noop,
              footnote: 'Les actus restent lisibles sans compte.',
            ),
          ),
        ),
      ],
    );
  }
}

class _Teaser extends StatelessWidget {
  const _Teaser({required this.kicker, required this.title});

  final String kicker;
  final String title;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AuthPalette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AuthPalette.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              kicker,
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
                color: AuthPalette.greenBright,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: GoogleFonts.barlowCondensed(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1,
                color: AuthPalette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('aperçus auth v2', (tester) async {
    await tester.runAsync(_loadFonts);

    await _shoot(tester, '01_inscription', const _InscriptionPreview());
    await _shoot(tester, '02_connexion', const _ConnexionPreview());
    await _shoot(tester, '03_invite_accueil', const _GuestAccueilPreview());
  }, skip: !_enabled);
}

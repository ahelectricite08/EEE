import 'package:dvcr/features/community/presentation/widgets/tribune_salon_skin.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  test('Coupe de France = bleu coupe ; Mercato = ambre (pas bleu)', () {
    final coupe = TribuneSalonSkin.of('Coupe de France');
    expect(coupe.color, homeCupBlue);
    expect(coupe.ink, homeCupBlue);

    final mercato = TribuneSalonSkin.of('Mercato');
    expect(mercato.color, homeMercatoAmber);
    expect(mercato.ink, homeMercatoAmber);
    expect(mercato.color, isNot(homeCupBlue));
    expect(mercato.color, isNot(homeRed));
  });
}

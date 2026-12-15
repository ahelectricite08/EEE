import 'package:flutter/services.dart';

/// Portrait droit et portrait retourné (0° / 180°). Jamais le paysage.
///
/// Les deux ensemble demandent à Android un portrait au capteur : sur une
/// Galaxy Tab (orientation naturelle = paysage), tenir la tablette à la
/// verticale affiche l’UI droite, comme un Kindle. `portraitUp` seul épingle
/// l’angle naturel, donc l’écran reste de travers.
const List<DeviceOrientation> kUprightPortraitOrientations = <DeviceOrientation>[
  DeviceOrientation.portraitUp,
  DeviceOrientation.portraitDown,
];

Future<void> lockUprightPortrait() {
  return SystemChrome.setPreferredOrientations(kUprightPortraitOrientations);
}

import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Règles de sync FFF partagées appareil admin / lecture app.
/// Miroir de `functions/lib/fff_sync_helpers.js` (mêmes décisions côté serveur).

bool _tzReady = false;

tz.Location _paris() {
  if (!_tzReady) {
    tz_data.initializeTimeZones();
    _tzReady = true;
  }
  return tz.getLocation('Europe/Paris');
}

/// "2027-01-16T00:00:00+00:00" + "18H30" → instant UTC (heure de Paris, quel
/// que soit le fuseau du téléphone). Null si la FFF n’a pas de date (report).
DateTime? fffKickoffParis(dynamic dateRaw, dynamic timeRaw) {
  if (dateRaw == null) return null;
  final parts =
      RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(dateRaw.toString());
  if (parts == null) return null;
  var h = 15;
  var min = 0;
  final tm = RegExp(r'(\d{1,2})\s*[H:]\s*(\d{2})', caseSensitive: false)
      .firstMatch('${timeRaw ?? ''}');
  if (tm != null) {
    h = int.parse(tm.group(1)!);
    min = int.parse(tm.group(2)!);
  }
  return tz.TZDateTime(
    _paris(),
    int.parse(parts.group(1)!),
    int.parse(parts.group(2)!),
    int.parse(parts.group(3)!),
    h,
    min,
  ).toUtc();
}

/// Coup d’envoi + ce délai sans score FFF → `finished` (score encore vide).
const fffFinishedGrace = Duration(minutes: 150);

/// Ne repasse jamais `live` ni un match déjà scoré en arrière.
String fffDeriveMatchStatus({
  required bool apiScored,
  required bool prevScored,
  String? prevStatus,
  DateTime? kickoff,
  required DateTime now,
}) {
  if (apiScored) return 'finished';
  if (prevStatus == 'live') return 'live';
  if (prevScored) return 'finished';
  if (kickoff == null) return prevStatus ?? 'upcoming';
  return kickoff.add(fffFinishedGrace).isAfter(now) ? 'upcoming' : 'finished';
}

const _teamStopwords = {
  'FC', 'F', 'C', 'CS', 'SC', 'ES', 'AS', 'US', 'UCS', 'RC', 'AC', 'UL', 'FP',
  'CSO', 'SF', 'OL', 'DE', 'DU', 'DES', 'LA', 'LE', 'LES', 'L', 'D', 'SUR',
  'ET', 'EN', 'FOOTBALL', 'FOOT', 'CLUB', 'SPORTIF', 'SPORTING', 'SPORT',
  'STADE', 'UNION', 'ENTENTE', 'ASSOCIATION', 'OLYMPIQUE', 'BEL', 'GDE',
};

const _accents = {
  'À': 'A', 'Â': 'A', 'Ä': 'A', 'Á': 'A', 'Ç': 'C', 'É': 'E', 'È': 'E',
  'Ê': 'E', 'Ë': 'E', 'Î': 'I', 'Ï': 'I', 'Í': 'I', 'Ô': 'O', 'Ö': 'O',
  'Ó': 'O', 'Ù': 'U', 'Û': 'U', 'Ü': 'U', 'Ú': 'U', 'Ÿ': 'Y', 'Œ': 'OE',
};

/// Mots significatifs d’un nom d’équipe (sans accents / sigles / "FC").
List<String> fffTeamTokens(String? name) {
  final up = (name ?? '').toUpperCase();
  final buf = StringBuffer();
  for (final ch in up.split('')) {
    buf.write(_accents[ch] ?? ch);
  }
  return buf
      .toString()
      .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ')
      .split(' ')
      .where(
        (w) =>
            w.length >= 3 &&
            !_teamStopwords.contains(w) &&
            !RegExp(r'^\d+$').hasMatch(w),
      )
      .toList();
}

bool _isSedanName(String? s) {
  final u = (s ?? '').toUpperCase();
  return u.contains('SEDAN') || u.contains('CSSA');
}

bool _teamsLookSame(String? a, String? b) {
  final ta = fffTeamTokens(a);
  final tb = fffTeamTokens(b).toSet();
  if (ta.isEmpty || tb.isEmpty) {
    return (a ?? '').trim().toUpperCase() == (b ?? '').trim().toUpperCase();
  }
  return ta.any(tb.contains);
}

/// Même affiche malgré des libellés différents ("FC HAYBES" / "F.C. DE
/// HAYBES"), domicile/extérieur dans n’importe quel ordre.
bool fffSameFixtureTeams(String? a1, String? a2, String? b1, String? b2) {
  final direct = _teamsLookSame(a1, b1) && _teamsLookSame(a2, b2);
  final swapped = _teamsLookSame(a1, b2) && _teamsLookSame(a2, b1);
  if (!direct && !swapped) return false;
  final sedanA = _isSedanName(a1) || _isSedanName(a2);
  final sedanB = _isSedanName(b1) || _isSedanName(b2);
  return sedanA == sedanB;
}

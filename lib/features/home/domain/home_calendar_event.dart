/// Événements hors match du calendrier d’Accueil (émissions, DVCR FC, coupes…).
/// Logique pure — la lecture Firestore est dans `CalendarEventsService`.
library;

/// Couleurs autorisées pour les catégories : palette DVCR, pas de néon.
class CalendarPaletteColor {
  final String hex;
  final String label;
  const CalendarPaletteColor(this.hex, this.label);

  int get argb => calendarColorFromHex(hex) ?? 0xFF0A1C18;
}

const calendarPalette = <CalendarPaletteColor>[
  CalendarPaletteColor('#0A4438', 'Vert DVCR'),
  CalendarPaletteColor('#C8A436', 'Or'),
  CalendarPaletteColor('#8E1B32', 'Bordeaux'),
  CalendarPaletteColor('#0A1C18', 'Encre'),
  CalendarPaletteColor('#3D6489', 'Bleu ardoise'),
  CalendarPaletteColor('#C0682C', 'Orange brique'),
];

/// `#RRGGBB` → ARGB opaque, `null` si illisible.
int? calendarColorFromHex(String? raw) {
  var t = (raw ?? '').trim();
  if (t.startsWith('#')) t = t.substring(1);
  if (t.length != 6) return null;
  final v = int.tryParse(t, radix: 16);
  return v == null ? null : 0xFF000000 | v;
}

class CalendarCategory {
  final String key;
  final String label;
  final String colorHex;
  final bool enabled;

  const CalendarCategory({
    required this.key,
    required this.label,
    required this.colorHex,
    this.enabled = true,
  });

  int get argb => calendarColorFromHex(colorHex) ?? 0xFF0A1C18;

  CalendarCategory copyWith({String? label, String? colorHex, bool? enabled}) =>
      CalendarCategory(
        key: key,
        label: label ?? this.label,
        colorHex: colorHex ?? this.colorHex,
        enabled: enabled ?? this.enabled,
      );

  static CalendarCategory? fromMap(Map<String, dynamic> m) {
    final key = (m['key'] ?? '').toString().trim();
    if (key.isEmpty) return null;
    final label = (m['label'] ?? '').toString().trim();
    final hex = (m['color'] ?? '').toString().trim();
    return CalendarCategory(
      key: key,
      label: label.isEmpty ? key.toUpperCase() : label,
      colorHex: calendarColorFromHex(hex) == null ? '#0A1C18' : hex,
      enabled: m['enabled'] != false,
    );
  }

  Map<String, dynamic> toMap() => {
        'key': key,
        'label': label,
        'color': colorHex,
        'enabled': enabled,
      };

  /// Catégorie inconnue (supprimée de la config) : encre + clé en majuscules.
  factory CalendarCategory.fallback(String key) => CalendarCategory(
        key: key,
        label: key.trim().isEmpty ? 'Événement' : key.toUpperCase(),
        colorHex: '#0A1C18',
      );
}

/// Valeurs initiales de `app_config/calendar_categories` (R1 / R2 restent les matchs).
const kDefaultCalendarCategories = <CalendarCategory>[
  CalendarCategory(key: 'emission', label: 'Émission', colorHex: '#3D6489'),
  CalendarCategory(key: 'dvcr_fc', label: 'DVCR FC', colorHex: '#C0682C'),
  CalendarCategory(key: 'coupe', label: 'Coupe', colorHex: '#8E1B32'),
  CalendarCategory(key: 'effectif', label: 'Effectif', colorHex: '#0A4438'),
];

/// Liens club pour événements calendrier « Effectif R1 / R2 ».
const kEffectifCalendarLinkR1 = 'https://cs-sedan.fr/effectifs#r1';
const kEffectifCalendarLinkR2 = 'https://cs-sedan.fr/effectifs#r2';

List<CalendarCategory> parseCalendarCategories(Object? raw) {
  if (raw is! List) return kDefaultCalendarCategories;
  final out = <CalendarCategory>[];
  final seen = <String>{};
  for (final e in raw) {
    if (e is! Map) continue;
    final c = CalendarCategory.fromMap(Map<String, dynamic>.from(e));
    if (c != null && seen.add(c.key)) out.add(c);
  }
  return out.isEmpty ? kDefaultCalendarCategories : out;
}

CalendarCategory calendarCategoryFor(
  String key,
  List<CalendarCategory> categories,
) {
  for (final c in categories) {
    if (c.key == key) return c;
  }
  return CalendarCategory.fallback(key);
}

class CalendarEvent {
  final String id;
  final String title;
  final String category;
  final DateTime startsAt;
  final DateTime? endsAt;
  final String? youtubeUrl;
  /// Lien hors YouTube (notif / ouverture). Ne remplace pas le bouton live YouTube.
  final String? linkUrl;
  final String? description;
  final String? imageUrl;
  final bool published;

  const CalendarEvent({
    required this.id,
    required this.title,
    required this.category,
    required this.startsAt,
    this.endsAt,
    this.youtubeUrl,
    this.linkUrl,
    this.description,
    this.imageUrl,
    this.published = true,
  });

  /// Sans heure de fin : un direct est considéré en cours pendant 3 h.
  static const defaultLiveDuration = Duration(hours: 3);

  DateTime get liveUntil {
    final end = endsAt;
    return end != null && end.isAfter(startsAt)
        ? end
        : startsAt.add(defaultLiveDuration);
  }

  bool get hasLiveLink => (youtubeUrl ?? '').trim().isNotEmpty;

  bool isOnAirAt(DateTime now) =>
      !now.isBefore(startsAt) && !now.isAfter(liveUntil);
}

/// Photo Débrief (3 micros, « Le Débrief spécial coupe »).
/// Bandeau 16:9 quand une émission n’a pas d’image personnalisée.
const kEmissionDefaultCoverAsset = 'assets/images/emission_default.jpg';

/// Clé `emission`, ou « Émission » saisi comme clé.
bool isEmissionCalendarCategory(String category) {
  final k = category
      .trim()
      .toLowerCase()
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ê', 'e');
  return k == 'emission';
}

/// Visuel local uniquement si la catégorie est Émission et `imageUrl` est vide.
/// Une URL déjà enregistrée n’est jamais remplacée.
bool calendarEventShowsEmissionDefaultCover(CalendarEvent event) {
  if ((event.imageUrl ?? '').trim().isNotEmpty) return false;
  return isEmissionCalendarCategory(event.category);
}

/// Publié et catégorie non désactivée (une clé inconnue reste visible).
bool isCalendarEventVisible(
  CalendarEvent e,
  List<CalendarCategory> categories,
) {
  if (!e.published) return false;
  for (final c in categories) {
    if (c.key == e.category) return c.enabled;
  }
  return true;
}

/// Événement avec lien YouTube en cours à [now] (le plus récent s’il y en a plusieurs).
CalendarEvent? liveCalendarEvent(
  Iterable<CalendarEvent> events,
  DateTime now, {
  List<CalendarCategory> categories = kDefaultCalendarCategories,
}) {
  CalendarEvent? best;
  for (final e in events) {
    if (!e.hasLiveLink || !isCalendarEventVisible(e, categories)) continue;
    if (!e.isOnAirAt(now)) continue;
    if (best == null || e.startsAt.isAfter(best.startsAt)) best = e;
  }
  return best;
}

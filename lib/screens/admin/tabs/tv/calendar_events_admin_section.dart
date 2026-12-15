import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../features/home/domain/home_affiche.dart'
    show homeAfficheDateLabel, homeKickoffHour;
import '../../../../features/home/domain/home_calendar_event.dart';
import '../../../../services/calendar_events_service.dart';
import '../../../../utils/youtube_parser.dart';
import '../../../../widgets/dvcr_toast.dart';
import '../../admin_form_widgets.dart';
import '../../admin_palette.dart';

TextStyle _label() => GoogleFonts.inter(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: adminGold,
      letterSpacing: 1.1,
    );

TextStyle _help() =>
    GoogleFonts.inter(fontSize: 11, color: adminGrey, height: 1.35);

/// Plafond partagé avec l’écran « Catégories du calendrier ».
const _maxCalendarCategories = 8;

/// Clés des onglets matchs : une catégorie d’événement ne doit pas les voler.
const _reservedEventCategoryKeys = {
  'tous',
  'planning',
  'favoris',
  'r1',
  'r2',
  'coupe',
  'amical',
  'autre',
};

String _newCategoryKey(String label, Iterable<String> taken) {
  const accents = {
    'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'à': 'a', 'â': 'a', 'ä': 'a',
    'ù': 'u', 'û': 'u', 'ü': 'u',
    'ô': 'o', 'ö': 'o',
    'î': 'i', 'ï': 'i',
    'ç': 'c',
  };
  var s = label.trim().toLowerCase();
  accents.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
  if (s.isEmpty) s = 'categorie';
  if (_reservedEventCategoryKeys.contains(s)) s = '${s}_event';
  final used = taken.toSet();
  var key = s;
  var i = 2;
  while (used.contains(key) || _reservedEventCategoryKeys.contains(key)) {
    key = '${s}_$i';
    i++;
  }
  return key;
}

/// Ouvre l’éditeur d’un événement hors match (création si [event] est null).
Future<bool?> showCalendarEventEditor(
  BuildContext context, {
  CalendarEvent? event,
}) async {
  final cats = await CalendarEventsService.fetchCategories()
      .catchError((_) => kDefaultCalendarCategories);
  if (!context.mounted) return null;
  return showDialog<bool>(
    context: context,
    builder: (_) => _CalendarEventEditorDialog(event: event, categories: cats),
  );
}

/// Feuille Accueil / admin : liste + création / édition des événements
/// du bandeau « Cette semaine ».
Future<void> showCalendarEventsManageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: adminBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (ctx) {
      final h = MediaQuery.sizeOf(ctx).height;
      return SizedBox(
        height: h * 0.9,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: adminHairline,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Calendrier Accueil',
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: adminInk,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fermer',
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded, color: adminInk),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: adminHairline),
              const Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 28),
                  child: CalendarEventsAdminSection(),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Émissions, DVCR FC, coupes… : événements hors match affichés dans le
/// bandeau « Cette semaine » de l’Accueil (et sur la carte À l’affiche quand
/// le direct YouTube est en cours).
class CalendarEventsAdminSection extends StatelessWidget {
  const CalendarEventsAdminSection({super.key});

  Future<void> _edit(BuildContext context, CalendarEvent? event) async {
    final saved = await showCalendarEventEditor(context, event: event);
    if (saved == true && context.mounted) {
      showDvcrSuccessToast(context, 'Événement enregistré.');
    }
  }

  /// Raccourci CM : Effectif R1 / R2 → événement calendrier avec lien club.
  Future<void> _addEffectifEvent(
    BuildContext context, {
    required String title,
    required String linkUrl,
  }) async {
    final cats = await CalendarEventsService.fetchCategories()
        .catchError((_) => kDefaultCalendarCategories);
    final hasEffectif = cats.any((c) => c.key == 'effectif');
    if (!hasEffectif) {
      await CalendarEventsService.saveCategories([
        ...cats,
        const CalendarCategory(
          key: 'effectif',
          label: 'Effectif',
          colorHex: '#0A4438',
        ),
      ]);
    }
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day, 18);
    await CalendarEventsService.save(
      CalendarEvent(
        id: '',
        title: title,
        category: 'effectif',
        startsAt: start,
        endsAt: start.add(const Duration(hours: 2)),
        linkUrl: linkUrl,
        description: 'Effectif CSSA — ouvrir le lien pour la page club.',
        published: true,
      ),
    );
    if (!context.mounted) return;
    showDvcrSuccessToast(context, '$title ajouté au calendrier Accueil.');
  }

  Future<void> _delete(BuildContext context, CalendarEvent e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer l’événement ?'),
        content: Text('« ${e.title} » disparaîtra du calendrier de l’app.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer', style: TextStyle(color: adminRed)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await CalendarEventsService.delete(e.id);
    } catch (err) {
      if (context.mounted) {
        showDvcrErrorToast(context, 'Erreur : $err');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('ÉVÉNEMENTS DU CALENDRIER', style: _label()),
            ),
            ElevatedButton.icon(
              onPressed: () => _edit(context, null),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nouvel événement'),
              style: ElevatedButton.styleFrom(
                backgroundColor: adminGreen,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Visibles dans « Cette semaine » sur l’Accueil (Favoris et Tous). '
          'Avec un lien YouTube, l’événement passe sur la carte À l’affiche '
          'pendant le direct — sauf si un match du CSSA est en cours.',
          style: _help(),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _addEffectifEvent(
                context,
                title: 'Effectif R1',
                linkUrl: kEffectifCalendarLinkR1,
              ),
              icon: const Icon(Icons.groups_rounded, size: 16),
              label: const Text('Effectif R1'),
            ),
            OutlinedButton.icon(
              onPressed: () => _addEffectifEvent(
                context,
                title: 'Effectif R2',
                linkUrl: kEffectifCalendarLinkR2,
              ),
              icon: const Icon(Icons.groups_outlined, size: 16),
              label: const Text('Effectif R2'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: CalendarEventsService.eventsRef
              .orderBy('startsAt', descending: true)
              .limit(200)
              .snapshots(),
          builder: (context, snap) {
            if (snap.hasError) {
              return Text('Erreur : ${snap.error}', style: _help());
            }
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(
                    color: adminGold,
                    strokeWidth: 2,
                  ),
                ),
              );
            }
            final all = [
              for (final d in snap.data!.docs)
                if (CalendarEventsService.fromDoc(d) case final e?) e,
            ];
            final now = DateTime.now();
            final upcoming = all.where((e) => !now.isAfter(e.liveUntil)).toList()
              ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
            final past = all.where((e) => now.isAfter(e.liveUntil)).toList();
            if (all.isEmpty) {
              return Text(
                'Aucun événement pour l’instant.',
                style: _help(),
              );
            }
            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: CalendarEventsService.categoriesRef.snapshots(),
              builder: (context, catSnap) {
                final cats =
                    parseCalendarCategories(catSnap.data?.data()?['items']);
                Widget tile(CalendarEvent e, {bool dim = false}) =>
                    _EventTile(
                      event: e,
                      category: calendarCategoryFor(e.category, cats),
                      dim: dim,
                      onEdit: () => _edit(context, e),
                      onDelete: () => _delete(context, e),
                    );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('À VENIR', style: _label().copyWith(fontSize: 11)),
                    const SizedBox(height: 6),
                    if (upcoming.isEmpty)
                      Text('Rien de prévu.', style: _help()),
                    for (final e in upcoming) tile(e),
                    if (past.isNotEmpty)
                      Theme(
                        data: Theme.of(context)
                            .copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                            'PASSÉS (${past.length})',
                            style: _label().copyWith(
                              fontSize: 11,
                              color: adminGrey,
                            ),
                          ),
                          children: [
                            for (final e in past) tile(e, dim: true),
                          ],
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  final CalendarEvent event;
  final CalendarCategory category;
  final bool dim;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _EventTile({
    required this.event,
    required this.category,
    required this.onEdit,
    required this.onDelete,
    this.dim = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color(category.argb);
    final end = event.endsAt;
    final hours = end != null && end.isAfter(event.startsAt)
        ? '${homeKickoffHour(event.startsAt)} – ${homeKickoffHour(end)}'
        : homeKickoffHour(event.startsAt);
    return Opacity(
      opacity: dim ? 0.6 : 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
        decoration: BoxDecoration(
          color: adminCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: adminBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 40,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title.isEmpty ? '(sans titre)' : event.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: adminTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${homeAfficheDateLabel(event.startsAt)} · $hours',
                        style: _help(),
                      ),
                      AdminStatusChip(
                        label: category.label.toUpperCase(),
                        color: color,
                      ),
                      AdminStatusChip(
                        label: event.published ? 'PUBLIÉ' : 'BROUILLON',
                        color: event.published ? adminGreenAccent : adminGrey,
                      ),
                      if (event.hasLiveLink)
                        const AdminStatusChip(
                          label: 'YOUTUBE',
                          color: adminRed,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Modifier',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_rounded, size: 18, color: adminGrey),
            ),
            IconButton(
              tooltip: 'Supprimer',
              onPressed: onDelete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: adminRed,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalendarEventEditorDialog extends StatefulWidget {
  final CalendarEvent? event;
  final List<CalendarCategory> categories;

  const _CalendarEventEditorDialog({
    required this.event,
    required this.categories,
  });

  @override
  State<_CalendarEventEditorDialog> createState() =>
      _CalendarEventEditorDialogState();
}

class _CalendarEventEditorDialogState
    extends State<_CalendarEventEditorDialog> {
  late final TextEditingController _title;
  late final TextEditingController _youtube;
  late final TextEditingController _link;
  late final TextEditingController _description;
  late final TextEditingController _image;
  late String _category;
  late List<CalendarCategory> _categories;
  late DateTime _start;
  DateTime? _end;
  late bool _published;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _title = TextEditingController(text: e?.title ?? '');
    _youtube = TextEditingController(text: e?.youtubeUrl ?? '')
      ..addListener(() => setState(() {}));
    _link = TextEditingController(text: e?.linkUrl ?? '');
    _description = TextEditingController(text: e?.description ?? '');
    _image = TextEditingController(text: e?.imageUrl ?? '')
      ..addListener(_onImageChanged);
    final enabled = widget.categories.where((c) => c.enabled).toList();
    _categories = List<CalendarCategory>.of(widget.categories);
    _category = e?.category ??
        (enabled.isNotEmpty ? enabled.first.key : widget.categories.first.key);
    final now = DateTime.now();
    _start = e?.startsAt.toLocal() ??
        DateTime(now.year, now.month, now.day, 20);
    _end = e?.endsAt?.toLocal();
    _published = e?.published ?? true;
  }

  void _onImageChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _title.dispose();
    _youtube.dispose();
    _link.dispose();
    _description.dispose();
    _image.removeListener(_onImageChanged);
    _image.dispose();
    super.dispose();
  }

  /// `null` = vide ; `''` = pas une URL http(s).
  String? _directLink() {
    final raw = _link.text.trim();
    if (raw.isEmpty) return null;
    if (raw.length > 300) return '';
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      return '';
    }
    return raw;
  }

  /// `null` = champ vide ; `''` = lien non reconnu.
  String? get _youtubeId {
    final raw = _youtube.text.trim();
    if (raw.isEmpty) return null;
    return YoutubeParser.extractId(raw) ?? '';
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    // Ne pas passer locale: — MaterialApp est déjà en fr_FR. Un locale sur
    // showDatePicker crée un Localizations.override async qui crash
    // DatePickerDialog (No MaterialLocalizations found).
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
      helpText: 'Date',
      useRootNavigator: true,
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Heure (heure de Paris)',
      useRootNavigator: true,
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _createCategory() async {
    if (_categories.length >= _maxCalendarCategories) {
      setState(() {
        _error =
            'Huit catégories maximum. Retires-en une dans « Catégories du calendrier ».';
      });
      return;
    }
    final created = await showDialog<CalendarCategory>(
      context: context,
      builder: (_) => _CreateCategoryDialog(existing: _categories),
    );
    if (created == null || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final latest = await CalendarEventsService.fetchCategories()
          .catchError((_) => _categories);
      final key = _newCategoryKey(created.label, latest.map((c) => c.key));
      final toSave = CalendarCategory(
        key: key,
        label: created.label,
        colorHex: created.colorHex,
      );
      final items = [
        for (final c in latest)
          if (c.key != key) c,
        toSave,
      ];
      if (items.length > _maxCalendarCategories) {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _error =
              'Huit catégories maximum. Retires-en une dans « Catégories du calendrier ».';
        });
        return;
      }
      await CalendarEventsService.saveCategories(items);
      if (!mounted) return;
      setState(() {
        _categories = items;
        _category = key;
        _saving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Catégorie non enregistrée : $e';
      });
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final ytId = _youtubeId;
    if (title.isEmpty) {
      setState(() => _error = 'Le titre est obligatoire.');
      return;
    }
    if (ytId == '') {
      setState(() => _error = 'Lien YouTube non reconnu.');
      return;
    }
    final link = _directLink();
    if (link == '') {
      setState(() => _error = 'Lien direct non reconnu (https://…).');
      return;
    }
    final end = _end;
    if (end != null && !end.isAfter(_start)) {
      setState(() => _error = 'La fin doit être après le début.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final image = _image.text.trim();
    final description = _description.text.trim();
    try {
      await CalendarEventsService.save(CalendarEvent(
        id: widget.event?.id ?? '',
        title: title,
        category: _category,
        startsAt: _start,
        endsAt: end,
        youtubeUrl: ytId == null
            ? null
            : YoutubeParser.canonicalUrl(_youtube.text.trim()),
        linkUrl: link,
        description: description.isEmpty ? null : description,
        imageUrl: image.isEmpty ? null : image,
        published: _published,
      ));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Erreur : $e';
        });
      }
    }
  }

  Widget _dateButton(String label, DateTime? value, VoidCallback onTap,
      {VoidCallback? onClear}) {
    return Expanded(
      child: InkWell(
        onTap: _saving ? null : onTap,
        borderRadius: BorderRadius.circular(adminPaperRadius),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            labelStyle: GoogleFonts.inter(fontSize: 12, color: adminGrey),
            filled: true,
            fillColor: adminSurface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(adminPaperRadius),
              borderSide: const BorderSide(color: adminHairline),
            ),
            suffixIcon: onClear != null && value != null
                ? IconButton(
                    tooltip: 'Retirer',
                    icon: const Icon(Icons.close_rounded, size: 16),
                    onPressed: onClear,
                  )
                : const Icon(Icons.event_rounded, size: 18, color: adminGrey),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          ),
          child: Text(
            value == null
                ? 'Optionnel (sinon 3 h)'
                : '${homeAfficheDateLabel(value)} · ${homeKickoffHour(value)}',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: value == null ? adminGrey : adminTextPrimary,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ytId = _youtubeId;
    final cats = [
      ..._categories.where((c) => c.enabled || c.key == _category),
      if (!_categories.any((c) => c.key == _category))
        CalendarCategory.fallback(_category),
    ];
    return AlertDialog(
      backgroundColor: adminCard,
      title: Text(
        widget.event == null ? 'Nouvel événement' : 'Modifier l’événement',
        style: GoogleFonts.inter(fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AdminField(ctrl: _title, label: 'Titre', hint: 'ex. Le Débrief'),
              const SizedBox(height: 10),
              Text('Catégorie', style: _help().copyWith(fontSize: 12)),
              const SizedBox(height: 6),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: adminSurface,
                  borderRadius: BorderRadius.circular(adminPaperRadius),
                  border: Border.all(color: adminHairline),
                ),
                child: Column(
                  children: [
                    for (final c in cats)
                      InkWell(
                        onTap: _saving
                            ? null
                            : () => setState(() => _category = c.key),
                        child: Container(
                          color: c.key == _category
                              ? adminGreen.withValues(alpha: 0.08)
                              : null,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: Color(c.argb),
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  c.label,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: c.key == _category
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: adminTextPrimary,
                                  ),
                                ),
                              ),
                              if (c.key == _category)
                                const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: adminGreen,
                                ),
                            ],
                          ),
                        ),
                      ),
                    const Divider(height: 1, color: adminHairline),
                    InkWell(
                      onTap: _saving ? null : _createCategory,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.add_rounded,
                              size: 18,
                              color: adminGreen,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Créer une catégorie',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: adminGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Elle s’affiche avec les événements (Accueil, calendrier). '
                'Favoris, R1, R2 et Coupes ne changent pas. '
                'Pour renommer ou masquer : « Catégories du calendrier ».',
                style: _help(),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _dateButton('Début', _start, () async {
                    final v = await _pickDateTime(_start);
                    if (v != null) setState(() => _start = v);
                  }),
                  const SizedBox(width: 10),
                  _dateButton(
                    'Fin',
                    _end,
                    () async {
                      final v = await _pickDateTime(
                        _end ?? _start.add(const Duration(hours: 2)),
                      );
                      if (v != null) setState(() => _end = v);
                    },
                    onClear: () => setState(() => _end = null),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AdminField(
                ctrl: _youtube,
                label: 'Lien YouTube du direct',
                hint: 'https://youtube.com/live/…',
              ),
              if (ytId != null) ...[
                const SizedBox(height: 4),
                Text(
                  ytId.isEmpty
                      ? 'Lien non reconnu — colle l’URL de la vidéo ou du live.'
                      : 'Vidéo reconnue ($ytId) · bouton « Regarder en direct ».',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: ytId.isEmpty ? adminRed : adminGreenAccent,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              AdminField(
                ctrl: _link,
                label: 'Lien direct (optionnel, hors YouTube)',
                hint: 'https://…',
              ),
              const SizedBox(height: 10),
              AdminField(
                ctrl: _description,
                label: 'Description (optionnel)',
                maxLines: 3,
              ),
              const SizedBox(height: 10),
              AdminField(
                ctrl: _image,
                label: 'Image (URL HTTPS, optionnel)',
                hint: isEmissionCalendarCategory(_category)
                    ? 'Vide = photo Débrief par défaut'
                    : null,
              ),
              if (isEmissionCalendarCategory(_category) &&
                  _image.text.trim().isEmpty) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 220,
                      height: 220 * 9 / 16,
                      child: Image.asset(
                        kEmissionDefaultCoverAsset,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sans URL, cette photo s’affiche dans la feuille '
                  '(Accueil et À l’affiche). Une adresse https:// la remplace. '
                  'Les événements qui ont déjà une image ne sont pas modifiés.',
                  style: _help(),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _published,
                activeThumbColor: adminGreen,
                onChanged:
                    _saving ? null : (v) => setState(() => _published = v),
                title: Text(
                  'Publié dans l’app',
                  style: GoogleFonts.inter(fontSize: 13),
                ),
                subtitle: Text(
                  _published
                      ? 'Visible par tous. Notification à l’heure de début, une seule fois.'
                      : 'Brouillon : invisible, pas de notification.',
                  style: _help(),
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: GoogleFonts.inter(fontSize: 12, color: adminRed),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: adminGreen,
            foregroundColor: Colors.white,
          ),
          child: Text(_saving ? 'Enregistrement…' : 'Enregistrer'),
        ),
      ],
    );
  }
}

class _CreateCategoryDialog extends StatefulWidget {
  final List<CalendarCategory> existing;

  const _CreateCategoryDialog({required this.existing});

  @override
  State<_CreateCategoryDialog> createState() => _CreateCategoryDialogState();
}

class _CreateCategoryDialogState extends State<_CreateCategoryDialog> {
  late final TextEditingController _name;
  late String _color;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController();
    final used = widget.existing.map((c) => c.colorHex.toUpperCase()).toSet();
    _color = calendarPalette
        .firstWhere(
          (p) => !used.contains(p.hex.toUpperCase()),
          orElse: () => calendarPalette.first,
        )
        .hex;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Indique un nom.');
      return;
    }
    if (widget.existing.any(
      (c) => c.label.toLowerCase() == name.toLowerCase(),
    )) {
      setState(() => _error = 'Cette catégorie existe déjà.');
      return;
    }
    Navigator.pop(
      context,
      CalendarCategory(
        key: _newCategoryKey(name, widget.existing.map((c) => c.key)),
        label: name,
        colorHex: _color,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: adminCard,
      title: Text(
        'Nouvelle catégorie',
        style: GoogleFonts.inter(fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AdminField(
              ctrl: _name,
              label: 'Nom',
              hint: 'ex. Stage, Loto, Assemblée',
            ),
            const SizedBox(height: 12),
            Text('Couleur', style: _help().copyWith(fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in calendarPalette)
                  Tooltip(
                    message: p.label,
                    child: InkWell(
                      onTap: () => setState(() => _color = p.hex),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: Color(p.argb),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: _color.toUpperCase() == p.hex.toUpperCase()
                                ? adminTextPrimary
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: GoogleFonts.inter(fontSize: 12, color: adminRed),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: adminGreen,
            foregroundColor: Colors.white,
          ),
          child: const Text('Créer'),
        ),
      ],
    );
  }
}

/// Libellé, couleur (palette DVCR) et activation des catégories d’événements.
class CalendarCategoriesAdminSection extends StatefulWidget {
  const CalendarCategoriesAdminSection({super.key});

  @override
  State<CalendarCategoriesAdminSection> createState() =>
      _CalendarCategoriesAdminSectionState();
}

class _CalendarCategoriesAdminSectionState
    extends State<CalendarCategoriesAdminSection> {
  List<CalendarCategory> _items = const [];
  final List<TextEditingController> _labels = [];
  bool _loading = true;
  bool _saving = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _labels) {
      c.dispose();
    }
    super.dispose();
  }

  void _setItems(List<CalendarCategory> items) {
    for (final c in _labels) {
      c.dispose();
    }
    _labels
      ..clear()
      ..addAll(items.map((c) => TextEditingController(text: c.label)));
    _items = [...items];
  }

  Future<void> _load() async {
    try {
      _setItems(await CalendarEventsService.fetchCategories());
    } catch (e) {
      _setItems(kDefaultCalendarCategories);
      _status = 'Lecture impossible ($e) — valeurs par défaut.';
    }
    if (mounted) setState(() => _loading = false);
  }

  String _slug(String label) {
    const accents = {'é': 'e', 'è': 'e', 'ê': 'e', 'à': 'a', 'â': 'a',
      'ù': 'u', 'û': 'u', 'ô': 'o', 'î': 'i', 'ï': 'i', 'ç': 'c'};
    var s = label.trim().toLowerCase();
    accents.forEach((k, v) => s = s.replaceAll(k, v));
    s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
    if (s.isEmpty) s = 'categorie';
    var key = s;
    var i = 2;
    while (_items.any((c) => c.key == key)) {
      key = '${s}_${i++}';
    }
    return key;
  }

  void _add() {
    final used = _items.map((c) => c.colorHex.toUpperCase()).toSet();
    final color = calendarPalette
        .firstWhere(
          (p) => !used.contains(p.hex.toUpperCase()),
          orElse: () => calendarPalette.last,
        )
        .hex;
    setState(() {
      _items.add(CalendarCategory(
        key: _slug('Nouvelle catégorie'),
        label: 'Nouvelle catégorie',
        colorHex: color,
      ));
      _labels.add(TextEditingController(text: 'Nouvelle catégorie'));
    });
  }

  Future<void> _save() async {
    final items = <CalendarCategory>[
      for (var i = 0; i < _items.length; i++)
        _items[i].copyWith(
          label: _labels[i].text.trim().isEmpty
              ? _items[i].label
              : _labels[i].text.trim(),
        ),
    ];
    setState(() {
      _saving = true;
      _status = null;
    });
    try {
      await CalendarEventsService.saveCategories(items);
      _status = 'Catégories enregistrées.';
    } catch (e) {
      _status = 'Erreur : $e';
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(
          child: CircularProgressIndicator(color: adminGold, strokeWidth: 2),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('CATÉGORIES DU CALENDRIER', style: _label()),
        const SizedBox(height: 6),
        Text(
          'R1 et R2 viennent des matchs. Ici : les catégories des événements '
          '(émissions, DVCR FC…). Couleurs limitées à la palette DVCR. '
          'Une catégorie désactivée masque ses événements dans l’app.',
          style: _help(),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < _items.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: adminCard,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: adminBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AdminField(
                        ctrl: _labels[i],
                        label: 'Libellé (${_items[i].key})',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch(
                      value: _items[i].enabled,
                      activeThumbColor: adminGreen,
                      onChanged: _saving
                          ? null
                          : (v) => setState(
                                () => _items[i] = _items[i].copyWith(enabled: v),
                              ),
                    ),
                    IconButton(
                      tooltip: 'Supprimer la catégorie',
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                                _items.removeAt(i);
                                _labels.removeAt(i).dispose();
                              }),
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: adminRed,
                        size: 18,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final p in calendarPalette)
                      Tooltip(
                        message: p.label,
                        child: InkWell(
                          onTap: _saving
                              ? null
                              : () => setState(
                                    () => _items[i] =
                                        _items[i].copyWith(colorHex: p.hex),
                                  ),
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Color(p.argb),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _items[i].colorHex.toUpperCase() ==
                                        p.hex.toUpperCase()
                                    ? adminTextPrimary
                                    : Colors.transparent,
                                width: 2.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        Row(
          children: [
            TextButton.icon(
              onPressed: _saving || _items.length >= _maxCalendarCategories
                  ? null
                  : _add,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Ajouter une catégorie'),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: adminGreen,
                foregroundColor: Colors.white,
              ),
              child: Text(_saving ? 'Enregistrement…' : 'Enregistrer'),
            ),
          ],
        ),
        if (_status != null)
          Text(
            _status!,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: _status!.startsWith('Erreur') ? adminRed : adminGreenAccent,
            ),
          ),
      ],
    );
  }
}

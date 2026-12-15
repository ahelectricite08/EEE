import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../features/home/domain/home_calendar_event.dart';
import '../matches/matches_helpers.dart';
import '../../services/calendar_events_service.dart';
import '../../services/manual_notification_queue.dart';
import 'profile_palette.dart';
import 'profile_type.dart';

/// Raccourci profil : choisir un match ou un événement, puis mettre en file
/// la même push que l’admin (sans ouvrir le back-office).
Future<void> showProfileSendNotifSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: profileSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (_) => const ProfileSendNotifSheet(),
  );
}

class ProfileSendNotifSheet extends StatefulWidget {
  const ProfileSendNotifSheet({super.key});

  @override
  State<ProfileSendNotifSheet> createState() => _ProfileSendNotifSheetState();
}

enum _Kind { match, event }

class _MatchPick {
  final String id;
  final String team1;
  final String team2;
  final String competition;
  final DateTime? kickoff;

  const _MatchPick({
    required this.id,
    required this.team1,
    required this.team2,
    this.competition = '',
    this.kickoff,
  });

  String get label => '$team1 vs $team2';
}

class _ProfileSendNotifSheetState extends State<ProfileSendNotifSheet> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();

  _Kind _kind = _Kind.match;
  bool _loading = true;
  bool _sending = false;
  String? _error;

  List<_MatchPick> _matches = const [];
  List<CalendarEvent> _events = const [];
  _MatchPick? _match;
  CalendarEvent? _event;

  static final _dateFmt = DateFormat("EEE d MMM · HH:mm", 'fr_FR');

  @override
  void initState() {
    super.initState();
    _titleCtrl.addListener(() => setState(() {}));
    _bodyCtrl.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final now = DateTime.now();
      final matchSnap = await FirebaseFirestore.instance
          .collection('matches')
          .where('status', isEqualTo: 'upcoming')
          .where('date', isGreaterThan: Timestamp.fromDate(now))
          .orderBy('date')
          .limit(40)
          .get();

      final matches = <_MatchPick>[];
      for (final d in matchSnap.docs) {
        final data = d.data();
        final t1 = (data['team1'] ?? '').toString().trim();
        final t2 = (data['team2'] ?? '').toString().trim();
        if (!isSedanTeam(t1) && !isSedanTeam(t2)) continue;
        final raw = data['date'];
        matches.add(
          _MatchPick(
            id: d.id,
            team1: t1.isEmpty ? '?' : t1,
            team2: t2.isEmpty ? '?' : t2,
            competition: (data['competition'] ?? '').toString().trim(),
            kickoff: raw is Timestamp ? raw.toDate() : null,
          ),
        );
        if (matches.length >= 20) break;
      }

      final from = now.subtract(const Duration(hours: 6));
      final to = now.add(const Duration(days: 21));
      QuerySnapshot<Map<String, dynamic>> eventSnap;
      try {
        eventSnap = await CalendarEventsService.eventsRef
            .where('published', isEqualTo: true)
            .where('startsAt', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
            .where('startsAt', isLessThan: Timestamp.fromDate(to))
            .orderBy('startsAt')
            .limit(30)
            .get();
      } on FirebaseException catch (e) {
        if (e.code != 'failed-precondition') rethrow;
        eventSnap = await CalendarEventsService.eventsRef
            .where('published', isEqualTo: true)
            .limit(80)
            .get();
      }

      final events = <CalendarEvent>[];
      for (final d in eventSnap.docs) {
        final e = CalendarEventsService.fromDoc(d);
        if (e == null) continue;
        if (e.startsAt.isBefore(from) || !e.startsAt.isBefore(to)) continue;
        events.add(e);
      }
      events.sort((a, b) => a.startsAt.compareTo(b.startsAt));

      if (!mounted) return;
      setState(() {
        _matches = matches;
        _events = events;
        _loading = false;
        _match ??= matches.isNotEmpty ? matches.first : null;
        _event ??= events.isNotEmpty ? events.first : null;
        _applyDefaults();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  void _setKind(_Kind kind) {
    if (_kind == kind) return;
    setState(() {
      _kind = kind;
      _applyDefaults();
    });
  }

  void _applyDefaults() {
    if (_kind == _Kind.match) {
      final m = _match;
      if (m == null) {
        _titleCtrl.clear();
        _bodyCtrl.clear();
        return;
      }
      _titleCtrl.text = _matchTitle(m);
      _bodyCtrl.text = _matchBody(m);
      return;
    }
    final e = _event;
    if (e == null) {
      _titleCtrl.clear();
      _bodyCtrl.clear();
      return;
    }
    _titleCtrl.text = e.title.trim().isEmpty ? 'Événement DVCR' : e.title.trim();
    _bodyCtrl.text = _calendarBody(e);
  }

  static String _matchTitle(_MatchPick m) => '⚽ ${m.team1} – ${m.team2}';

  static String _matchBody(_MatchPick m) {
    final parts = <String>[];
    final comp = _competitionLabel(m.competition);
    if (comp.isNotEmpty) parts.add(comp);
    if (m.kickoff != null) parts.add(_dateFmt.format(m.kickoff!));
    if (parts.isEmpty) {
      return 'Tous les détails du match sont dans l’app.';
    }
    return '${parts.join(' · ')}. Tous les détails dans l’app.';
  }

  static String _competitionLabel(String raw) {
    final c = raw.trim();
    if (c.isEmpty || c.toLowerCase() == 'championnat') return 'Régional 1';
    return c;
  }

  static String _calendarBody(CalendarEvent e) {
    final desc = (e.description ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (desc.length >= 8) {
      return desc.length > 140 ? '${desc.substring(0, 137)}…' : desc;
    }
    final url = _eventUrl(e);
    if (url != null) return 'C’est parti — ouvre le lien.';
    return 'C’est parti.';
  }

  static String? _eventUrl(CalendarEvent e) {
    for (final raw in [e.youtubeUrl, e.linkUrl]) {
      final v = (raw ?? '').trim();
      if (RegExp(r'^https?:\/\/', caseSensitive: false).hasMatch(v)) return v;
    }
    return null;
  }

  bool get _canSend {
    if (_sending) return false;
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) return false;
    if (title.length > ManualNotificationQueue.maxTitle) return false;
    if (body.length > ManualNotificationQueue.maxBody) return false;
    if (_kind == _Kind.match) return _match != null;
    return _event != null;
  }

  Future<void> _send() async {
    if (!_canSend) return;
    setState(() => _sending = true);
    try {
      if (_kind == _Kind.match) {
        final m = _match!;
        await ManualNotificationQueue.enqueueMatchReminder(
          matchId: m.id,
          title: _titleCtrl.text,
          body: _bodyCtrl.text,
        );
      } else {
        final e = _event!;
        await ManualNotificationQueue.enqueueCalendarEvent(
          eventId: e.id,
          title: _titleCtrl.text,
          body: _bodyCtrl.text,
          url: _eventUrl(e),
        );
        // Évite un second push du cron à l’heure de début.
        try {
          await CalendarEventsService.eventsRef.doc(e.id).set(
            {
              'notifSent': true,
              'notifSentAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
        } catch (_) {}
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Notification mise en file.',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: profileGreen,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Envoi impossible : $e',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          behavior: SnackBarBehavior.floating,
          backgroundColor: profileRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final safe = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.88,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: profileBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Envoyer une notification',
                          style: ProfileType.title,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Choisis un match ou un événement, ajuste le texte, envoie.',
                          style: ProfileType.caption,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: profileMutedText),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _KindToggle(kind: _kind, onChanged: _setKind),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: profileGreen),
                    )
                  : _error != null
                      ? _ErrorPane(message: _error!, onRetry: _load)
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                          children: [
                            Text(
                              _kind == _Kind.match
                                  ? 'Matchs Sedan / CSSA à venir'
                                  : 'Événements publiés',
                              style: ProfileType.kicker,
                            ),
                            const SizedBox(height: 8),
                            if (_kind == _Kind.match) ...[
                              if (_matches.isEmpty)
                                const _EmptyHint(
                                  text: 'Aucun match Sedan à venir.',
                                )
                              else
                                for (final m in _matches)
                                  _PickTile(
                                    selected: _match?.id == m.id,
                                    title: m.label,
                                    subtitle: m.kickoff == null
                                        ? 'Date inconnue'
                                        : _dateFmt.format(m.kickoff!),
                                    icon: Icons.sports_soccer_rounded,
                                    onTap: () => setState(() {
                                      _match = m;
                                      _applyDefaults();
                                    }),
                                  ),
                            ] else ...[
                              if (_events.isEmpty)
                                const _EmptyHint(
                                  text: 'Aucun événement publié sur les 3 semaines.',
                                )
                              else
                                for (final e in _events)
                                  _PickTile(
                                    selected: _event?.id == e.id,
                                    title: e.title,
                                    subtitle:
                                        '${calendarCategoryFor(e.category, kDefaultCalendarCategories).label} · ${_dateFmt.format(e.startsAt)}',
                                    icon: Icons.event_rounded,
                                    onTap: () => setState(() {
                                      _event = e;
                                      _applyDefaults();
                                    }),
                                  ),
                            ],
                            const SizedBox(height: 18),
                            Text('Titre', style: ProfileType.kicker),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _titleCtrl,
                              maxLength: ManualNotificationQueue.maxTitle,
                              style: ProfileType.label,
                              decoration: _fieldDeco('Titre de la notification'),
                            ),
                            const SizedBox(height: 8),
                            Text('Message', style: ProfileType.kicker),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _bodyCtrl,
                              maxLines: 4,
                              maxLength: ManualNotificationQueue.maxBody,
                              style: ProfileType.body.copyWith(color: profileText),
                              decoration: _fieldDeco('Texte affiché sous le titre'),
                            ),
                          ],
                        ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, safe + 14),
              child: FilledButton(
                onPressed: _canSend ? _send : null,
                style: FilledButton.styleFrom(
                  backgroundColor: profileGreen,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: profileSurfaceMuted,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _sending
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'ENVOYER',
                        style: GoogleFonts.barlowCondensed(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _fieldDeco(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: ProfileType.caption,
      filled: true,
      fillColor: profileBg,
      counterStyle: ProfileType.caption,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: profileHairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: profileHairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: profileGreenBright, width: 1.4),
      ),
    );
  }
}

class _KindToggle extends StatelessWidget {
  final _Kind kind;
  final ValueChanged<_Kind> onChanged;

  const _KindToggle({required this.kind, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: profileBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: profileHairline),
      ),
      child: Row(
        children: [
          Expanded(
            child: _seg(
              label: 'Match',
              selected: kind == _Kind.match,
              onTap: () => onChanged(_Kind.match),
            ),
          ),
          Expanded(
            child: _seg(
              label: 'Événement',
              selected: kind == _Kind.event,
              onTap: () => onChanged(_Kind.event),
            ),
          ),
        ],
      ),
    );
  }

  Widget _seg({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? profileGreen : Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : profileMutedText,
            ),
          ),
        ),
      ),
    );
  }
}

class _PickTile extends StatelessWidget {
  final bool selected;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _PickTile({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? profileGreen.withValues(alpha: 0.08) : profileBg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? profileGreenBright.withValues(alpha: 0.55)
                    : profileHairline,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? profileGreen : profileMutedText,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: ProfileType.label.copyWith(fontSize: 13),
                      ),
                      const SizedBox(height: 2),
                      Text(subtitle, style: ProfileType.caption),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: profileGreenBright,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String text;
  const _EmptyHint({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Text(text, style: ProfileType.body),
    );
  }
}

class _ErrorPane extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorPane({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(message, style: ProfileType.body, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          TextButton(
            onPressed: onRetry,
            child: Text(
              'Réessayer',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: profileGreen,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

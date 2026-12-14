import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/calendar_theme.dart';
import 'calendar_v2_hooks.dart';
import 'calendar_v2_logic.dart';
import 'calendar_v2_style.dart';

/// Choix fait dans la feuille (`team == null` → « Aucune »).
class CalendarTeamPick {
  final String? team;

  const CalendarTeamPick(this.team);
}

/// Feuille « Mon équipe favorite » : recherche, CSSA épinglé, « Aucune », puis
/// les clubs du R1 en cours. Retourne null si fermée sans choix.
Future<CalendarTeamPick?> showCalendarV2TeamSheet(
  BuildContext context, {
  required String? current,
  required List<CalendarTeamOption> teams,
  required CalendarV2Hooks hooks,
  String? sedanLogo,
  Future<List<CalendarTeamOption>> Function()? moreTeams,
}) {
  return showModalBottomSheet<CalendarTeamPick>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: CalendarTheme.scaffold,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => CalendarV2TeamSheet(
      current: current,
      teams: teams,
      hooks: hooks,
      sedanLogo: sedanLogo,
      moreTeams: moreTeams,
    ),
  );
}

class CalendarV2TeamSheet extends StatefulWidget {
  final String? current;
  final List<CalendarTeamOption> teams;
  final CalendarV2Hooks hooks;
  final String? sedanLogo;
  final Future<List<CalendarTeamOption>> Function()? moreTeams;

  const CalendarV2TeamSheet({
    super.key,
    required this.current,
    required this.teams,
    required this.hooks,
    this.sedanLogo,
    this.moreTeams,
  });

  @override
  State<CalendarV2TeamSheet> createState() => _CalendarV2TeamSheetState();
}

class _CalendarV2TeamSheetState extends State<CalendarV2TeamSheet> {
  late List<CalendarTeamOption> _teams = widget.teams;
  String _query = '';

  @override
  void initState() {
    super.initState();
    final more = widget.moreTeams;
    if (more != null) {
      more().then((clubs) {
        if (!mounted) return;
        setState(() => _teams = [for (final t in clubs) _withLogo(t)]);
      }, onError: (_) {});
    }
  }

  CalendarTeamOption _withLogo(CalendarTeamOption t) {
    for (final o in widget.teams) {
      if (o.name == t.name) return o;
    }
    return t;
  }

  void _pick(String? team) => Navigator.pop(context, CalendarTeamPick(team));

  bool _isCurrent(String team) =>
      calendarIsFavoriteTeamName(team, widget.current);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final results = calendarSearchTeams(_teams, _query);
    final searching = _query.trim().isNotEmpty;
    final sedanVisible = !searching ||
        calendarSearchTeams(
          const [CalendarTeamOption(kCalendarSedanTeam)],
          _query,
        ).isNotEmpty ||
        'CSSA'.contains(_query.trim().toUpperCase());
    final currentName = widget.current?.trim() ?? '';
    final hasFavorite = currentName.isNotEmpty;
    final orphan = hasFavorite &&
            !calendarIsFavoriteTeamName(kCalendarSedanTeam, currentName) &&
            !results.any((t) => calendarIsFavoriteTeamName(t.name, currentName))
        ? currentName
        : null;
    final showOrphan = orphan != null &&
        calendarSearchTeams(
          [CalendarTeamOption(orphan)],
          _query,
        ).isNotEmpty;

    final rows = <Widget>[
      if (sedanVisible) ...[
        const _SectionLabel('LE CLUB'),
        _TeamTile(
          name: kCalendarSedanTeam,
          caption: 'Équipe première et réserve',
          crest: widget.hooks.crest(
            context,
            widget.sedanLogo,
            kCalendarSedanTeam,
            38,
          ),
          selected: _isCurrent(kCalendarSedanTeam),
          onTap: () => _pick(kCalendarSedanTeam),
        ),
      ],
      if (!searching)
        _TeamTile(
          name: 'Aucune équipe',
          caption: 'L’onglet ★ Favoris restera vide',
          crest: const _NoneCrest(),
          selected: !hasFavorite,
          muted: true,
          onTap: () => _pick(null),
        ),
      _SectionLabel(
        searching
            ? '${results.length + (showOrphan ? 1 : 0)} RÉSULTAT${results.length + (showOrphan ? 1 : 0) > 1 ? 'S' : ''}'
            : 'RÉGIONAL 1',
      ),
      if (showOrphan && orphan != null)
        _TeamTile(
          name: orphan,
          caption: 'Plus au classement R1 cette saison',
          crest: widget.hooks.crest(context, null, orphan, 38),
          selected: true,
          onTap: () => _pick(orphan),
        ),
      if (results.isEmpty && !showOrphan)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Text(
            'Aucun club ne correspond.',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: CalendarTheme.textMuted,
            ),
          ),
        ),
    ];

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: media.size.height * 0.86,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: CalendarTheme.hairline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CalendarTheme.gutter,
                14,
                8,
                0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 15,
                              color: CalendarTheme.gold,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'FAVORIS',
                              style: CalendarV2Type.kicker.copyWith(
                                color: CalendarTheme.goldDeep,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Transform(
                          transform: Matrix4.skewX(-0.12),
                          child: Text(
                            'MON ÉQUIPE FAVORITE',
                            style: CalendarV2Type.monthTitle.copyWith(
                              fontSize: 27,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ses matchs s’affichent dans l’onglet ★ Favoris.',
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: CalendarTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Fermer',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: CalendarTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                CalendarTheme.gutter,
                14,
                CalendarTheme.gutter,
                6,
              ),
              child: _SearchField(
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  CalendarTheme.gutter,
                  4,
                  CalendarTheme.gutter,
                  16 + media.padding.bottom,
                ),
                itemCount: rows.length + results.length,
                itemBuilder: (context, i) {
                  if (i < rows.length) return rows[i];
                  final t = results[i - rows.length];
                  return _TeamTile(
                    name: t.name,
                    crest: widget.hooks.crest(context, t.logo, t.name, 38),
                    selected: _isCurrent(t.name),
                    onTap: () => _pick(t.name),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const _SearchField({required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(14));
    return TextField(
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: CalendarTheme.ink,
      ),
      decoration: InputDecoration(
        hintText: 'Rechercher un club',
        hintStyle: GoogleFonts.inter(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: CalendarTheme.textSoft,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: CalendarTheme.textMuted,
        ),
        filled: true,
        fillColor: CalendarTheme.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        enabledBorder: const OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: CalendarTheme.hairline),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: CalendarTheme.green, width: 1.6),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 0, 8),
      child: Row(
        children: [
          Container(width: 14, height: 2.5, color: CalendarTheme.green),
          const SizedBox(width: 8),
          Text(text, style: CalendarV2Type.kicker),
        ],
      ),
    );
  }
}

class _TeamTile extends StatelessWidget {
  final String name;
  final String? caption;
  final Widget crest;
  final bool selected;
  final bool muted;
  final VoidCallback onTap;

  const _TeamTile({
    required this.name,
    required this.crest,
    required this.selected,
    required this.onTap,
    this.caption,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: name,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: selected
                    ? CalendarTheme.green.withValues(alpha: 0.07)
                    : CalendarTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color:
                      selected ? CalendarTheme.green : CalendarTheme.hairline,
                  width: selected ? 1.6 : 1,
                ),
              ),
              child: Row(
                children: [
                  SizedBox(width: 38, height: 38, child: crest),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.barlowCondensed(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                            height: 1.05,
                            color: muted
                                ? CalendarTheme.textMuted
                                : selected
                                    ? CalendarTheme.green
                                    : CalendarTheme.ink,
                          ),
                        ),
                        if (caption != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            caption!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: CalendarTheme.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _Check(selected: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Check extends StatelessWidget {
  final bool selected;

  const _Check({required this.selected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? CalendarTheme.green : Colors.transparent,
        border: Border.all(
          color: selected ? CalendarTheme.green : CalendarTheme.hairline,
          width: 1.6,
        ),
      ),
      child: selected
          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
          : null,
    );
  }
}

class _NoneCrest extends StatelessWidget {
  const _NoneCrest();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: CalendarTheme.hairline, width: 1.4),
      ),
      child: const Icon(
        Icons.star_border_rounded,
        size: 20,
        color: CalendarTheme.textSoft,
      ),
    );
  }
}

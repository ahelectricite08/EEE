import 'package:dvcr/features/home/domain/home_affiche.dart';
import 'package:dvcr/features/home/domain/home_calendar_event.dart';
import 'package:dvcr/features/home/domain/home_week_sheet.dart';
import 'package:dvcr/services/live_state_service.dart';
import 'package:dvcr/widgets/dvcr_match_card.dart';
import 'package:dvcr/widgets/youtube_logo.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'home_affiche_widgets.dart';
import 'home_theme.dart';
import 'home_type.dart';

/// Coins hauts des feuilles d’Accueil (semaine, À l’affiche, événement).
const double homeSheetRadius = 24;

const homeSheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(homeSheetRadius)),
);

TextStyle _sheetTitle() => GoogleFonts.barlowCondensed(
      fontSize: 30,
      fontWeight: FontWeight.w900,
      height: 1,
      letterSpacing: -0.3,
      color: HomeTheme.ink,
    );

// ── Actions ─────────────────────────────────────────────────────────────────

class HomeSheetAction {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;

  /// Pastille verte pleine (action principale).
  final bool primary;

  /// Remplace la pastille d’icône (ex. logo YouTube).
  final Widget? leading;

  /// Non nul : interrupteur à droite au lieu du chevron.
  final bool? toggleValue;
  final ValueChanged<bool>? onToggle;

  const HomeSheetAction({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.primary = false,
    this.leading,
    this.toggleValue,
    this.onToggle,
  });

  /// « Regarder sur YouTube — Drapeau Vert Carton Rouge ».
  factory HomeSheetAction.youtube({VoidCallback? onTap, bool live = false}) =>
      HomeSheetAction(
        icon: Icons.play_arrow_rounded,
        title: live ? 'Regarder en direct sur YouTube' : 'Regarder sur YouTube',
        subtitle: 'Drapeau Vert Carton Rouge',
        leading: const YoutubeLogo(height: 18),
        onTap: onTap,
      );

  bool get isToggle => toggleValue != null;
}

/// Groupe d’actions : une carte arrondie, lignes séparées par un filet.
class HomeSheetActionGroup extends StatelessWidget {
  final List<HomeSheetAction> actions;

  const HomeSheetActionGroup({super.key, required this.actions});

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty) return const SizedBox.shrink();
    return Container(
      decoration: BoxDecoration(
        color: HomeTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: HomeTheme.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0)
                const Divider(
                  height: 1,
                  thickness: 1,
                  indent: 60,
                  color: HomeTheme.hairline,
                ),
              _ActionRow(action: actions[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final HomeSheetAction action;

  const _ActionRow({required this.action});

  @override
  Widget build(BuildContext context) {
    final a = action;
    final onTap = a.isToggle
        ? (a.onToggle == null ? null : () => a.onToggle!(!a.toggleValue!))
        : a.onTap;
    final leading = a.leading != null
        ? SizedBox(width: 34, height: 34, child: Center(child: a.leading))
        : Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: a.primary ? HomeTheme.green : HomeTheme.surfaceMuted,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              a.icon,
              size: 19,
              color: a.primary ? Colors.white : HomeTheme.green,
            ),
          );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.title,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: HomeTheme.text,
                      height: 1.2,
                    ),
                  ),
                  if (a.subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      a.subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: HomeType.meta.copyWith(fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (a.isToggle)
              Switch.adaptive(
                value: a.toggleValue!,
                onChanged: a.onToggle,
                activeThumbColor: Colors.white,
                activeTrackColor: HomeTheme.green,
              )
            else
              const Icon(
                Icons.chevron_right_rounded,
                color: HomeTheme.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}

// ── Cadre commun ────────────────────────────────────────────────────────────

/// Poignée, titre condensé, retour (détail d’une journée) et fermeture.
class HomeSheetHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onBack;
  final VoidCallback? onClose;

  const HomeSheetHeader({
    super.key,
    required this.title,
    this.onBack,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: HomeTheme.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (onBack != null) ...[
              IconButton(
                onPressed: onBack,
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: HomeTheme.ink,
                ),
                tooltip: 'Retour à la journée',
                visualDensity: VisualDensity.compact,
              ),
              const SizedBox(width: 2),
            ],
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: Align(
                  key: ValueKey(title),
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title, maxLines: 1, style: _sheetTitle()),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: onClose ?? () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.close_rounded, color: HomeTheme.ink),
              tooltip: 'Fermer',
            ),
          ],
        ),
      ],
    );
  }
}

EdgeInsets _sheetPadding(BuildContext context) => EdgeInsets.fromLTRB(
      HomeTheme.gutter,
      10,
      HomeTheme.gutter,
      16 + MediaQuery.paddingOf(context).bottom,
    );

// ── À l’affiche ─────────────────────────────────────────────────────────────

/// Feuille de la carte « À l’affiche » : EN DIRECT (carte live complète) ou
/// MATCH À VENIR (carte riche), puis le groupe d’actions.
class HomeAfficheSheetBody extends StatelessWidget {
  final HomeAfficheState state;
  final List<HomeSheetAction> actions;
  final VoidCallback? onClose;
  final DateTime? now;

  const HomeAfficheSheetBody({
    super.key,
    required this.state,
    required this.actions,
    this.onClose,
    this.now,
  });

  @override
  Widget build(BuildContext context) {
    final clock = now ?? DateTime.now();
    final match = state.match;
    return Padding(
      padding: _sheetPadding(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeSheetHeader(
            title: state.isLive ? 'EN DIRECT' : 'MATCH À VENIR',
            onClose: onClose,
          ),
          const SizedBox(height: 8),
          if (state.isLive || match == null)
            HomeAfficheCard(state: state, inSheet: true, now: clock)
          else
            DvcrMatchCard(
              data: DvcrMatchCardData.fromMatch(match, now: clock),
            ),
          const SizedBox(height: 14),
          HomeSheetActionGroup(actions: actions),
        ],
      ),
    );
  }
}

// ── Cette semaine ───────────────────────────────────────────────────────────

/// Carte riche d’une ligne de la feuille du jour (sans données du direct).
DvcrMatchCardData homeSheetCardData(
  HomeSheetEntry entry, {
  required DateTime now,
  List<CalendarCategory> categories = kDefaultCalendarCategories,
  LiveHubState? hub,
  String? favoriteTeam,
}) {
  final event = entry.event;
  if (event != null) {
    return DvcrMatchCardData.fromEvent(
      event,
      calendarCategoryFor(event.category, categories),
      now: now,
    );
  }
  return DvcrMatchCardData.fromMatch(
    entry.match!,
    now: now,
    hub: hub,
    favoriteTeam: favoriteTeam,
  );
}

/// Feuille d’un jour du bandeau. Un seul élément : son détail directement
/// (titre d’état). Plusieurs : titre du jour + pile de cartes ; une carte
/// ouvre son détail dans la même feuille (flèche retour).
class HomeWeekDaySheetBody extends StatefulWidget {
  final HomeWeekDay day;
  final List<CalendarCategory> categories;
  final DateTime? now;

  /// Sous la carte dans le détail : actions, visuel, description.
  final Widget Function(BuildContext context, HomeSheetEntry entry)?
      detailBuilder;

  /// Remplace [homeSheetCardData] (score / minute du direct).
  final DvcrMatchCardData Function(HomeSheetEntry entry)? cardData;

  /// Détail ouvert d’emblée (aperçus).
  final int? initialIndex;

  /// Direct lancé (`live/current`) : titre « EN DIRECT » et carte DIRECT.
  final LiveHubState? liveHub;

  /// Équipe suivie — bandes vert / rouge R1 / bleu coupe.
  final String? favoriteTeam;

  const HomeWeekDaySheetBody({
    super.key,
    required this.day,
    this.categories = kDefaultCalendarCategories,
    this.now,
    this.detailBuilder,
    this.cardData,
    this.initialIndex,
    this.liveHub,
    this.favoriteTeam,
  });

  @override
  State<HomeWeekDaySheetBody> createState() => _HomeWeekDaySheetBodyState();
}

class _HomeWeekDaySheetBodyState extends State<HomeWeekDaySheetBody> {
  late List<HomeSheetEntry> _entries;
  int? _selected;

  @override
  void initState() {
    super.initState();
    _entries = homeWeekSheetEntries(widget.day);
    _selected = _entries.length == 1 ? 0 : widget.initialIndex;
  }

  @override
  void didUpdateWidget(HomeWeekDaySheetBody old) {
    super.didUpdateWidget(old);
    if (old.day != widget.day) {
      _entries = homeWeekSheetEntries(widget.day);
      final s = _selected;
      if (_entries.length == 1) {
        _selected = 0;
      } else if (s != null && s >= _entries.length) {
        _selected = null;
      }
    }
  }

  DvcrMatchCardData _data(HomeSheetEntry e, DateTime now) =>
      widget.cardData?.call(e) ??
      homeSheetCardData(
        e,
        now: now,
        categories: widget.categories,
        hub: widget.liveHub,
        favoriteTeam: widget.favoriteTeam,
      );

  @override
  Widget build(BuildContext context) {
    final now = widget.now ?? DateTime.now();
    final selected = _selected;
    final single = _entries.length == 1;
    final title = selected == null
        ? homeDaySheetTitle(widget.day.day)
        : homeSheetStateTitle(
            _entries[selected],
            now: now,
            categories: widget.categories,
            hub: widget.liveHub,
          );

    final Widget content;
    if (selected == null) {
      content = ListView.separated(
        key: const ValueKey('day-list'),
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 4),
        itemCount: _entries.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) => DvcrMatchCard(
          data: _data(_entries[i], now),
          showChevron: true,
          compact: true,
          onTap: () => setState(() => _selected = i),
        ),
      );
    } else {
      final entry = _entries[selected];
      content = SingleChildScrollView(
        key: ValueKey('day-detail-$selected'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DvcrMatchCard(data: _data(entry, now)),
            if (widget.detailBuilder != null) ...[
              const SizedBox(height: 14),
              widget.detailBuilder!(context, entry),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: _sheetPadding(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeSheetHeader(
            title: title,
            onBack: single || selected == null
                ? null
                : () => setState(() => _selected = null),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.topCenter,
                  children: [...previous, if (current != null) current],
                ),
                transitionBuilder: (child, anim) {
                  final forward = child.key != const ValueKey('day-list');
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset(forward ? 0.08 : -0.08, 0),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  );
                },
                child: content,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Événement du calendrier ─────────────────────────────────────────────────

/// Sous la carte d’un événement : visuel, description, « Regarder sur YouTube ».
class HomeEventSheetDetails extends StatelessWidget {
  final CalendarEvent event;
  final DateTime? now;
  final VoidCallback? onWatch;
  /// Lien hors YouTube (ex. effectif club).
  final VoidCallback? onOpenLink;

  /// Visuel optionnel (déjà dimensionné / `cacheWidth` par l’appelant).
  final Widget? image;

  const HomeEventSheetDetails({
    super.key,
    required this.event,
    this.now,
    this.onWatch,
    this.onOpenLink,
    this.image,
  });

  /// Image passée par l’appelant, sinon la photo Débrief pour une émission
  /// sans `imageUrl`. Les autres catégories restent sans bandeau.
  Widget? _banner(BuildContext context) {
    final given = image;
    if (given != null) return given;
    if (!calendarEventShowsEmissionDefaultCover(event)) return null;
    final cache = (MediaQuery.sizeOf(context).width *
            MediaQuery.devicePixelRatioOf(context))
        .round()
        .clamp(64, 1080)
        .toInt();
    return Image.asset(
      kEmissionDefaultCoverAsset,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      filterQuality: FilterQuality.medium,
      cacheWidth: cache,
    );
  }

  @override
  Widget build(BuildContext context) {
    final clock = now ?? DateTime.now();
    final description = event.description?.trim() ?? '';
    final banner = _banner(context);
    final link = (event.linkUrl ?? '').trim();
    final actions = <HomeSheetAction>[
      if (event.hasLiveLink)
        HomeSheetAction.youtube(
          onTap: onWatch,
          live: event.isOnAirAt(clock),
        ),
      if (link.isNotEmpty)
        HomeSheetAction(
          icon: Icons.open_in_new_rounded,
          title: event.category == 'effectif'
              ? 'Voir l’effectif sur cs-sedan.fr'
              : 'Ouvrir le lien',
          subtitle: link.replaceFirst(RegExp(r'^https?://'), ''),
          onTap: onOpenLink,
          primary: !event.hasLiveLink,
        ),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (actions.isNotEmpty) ...[
          HomeSheetActionGroup(actions: actions),
          const SizedBox(height: 14),
        ],
        if (banner != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: AspectRatio(aspectRatio: 16 / 9, child: banner),
          ),
          const SizedBox(height: 14),
        ],
        if (description.isNotEmpty)
          Text(
            description,
            style: GoogleFonts.inter(
              fontSize: 14,
              height: 1.45,
              color: HomeTheme.text,
            ),
          ),
      ],
    );
  }
}

/// Feuille d’un événement (titre = catégorie, ex. « ÉMISSION »).
class HomeCalendarEventSheetBody extends StatelessWidget {
  final CalendarEvent event;
  final CalendarCategory category;
  final DateTime? now;
  final VoidCallback? onWatch;
  final VoidCallback? onOpenLink;
  final VoidCallback? onClose;
  final Widget? image;

  const HomeCalendarEventSheetBody({
    super.key,
    required this.event,
    required this.category,
    this.now,
    this.onWatch,
    this.onOpenLink,
    this.onClose,
    this.image,
  });

  @override
  Widget build(BuildContext context) {
    final clock = now ?? DateTime.now();
    return Padding(
      padding: _sheetPadding(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HomeSheetHeader(
            title: category.label.toUpperCase(),
            onClose: onClose,
          ),
          const SizedBox(height: 8),
          DvcrMatchCard(
            data: DvcrMatchCardData.fromEvent(event, category, now: clock),
          ),
          const SizedBox(height: 14),
          HomeEventSheetDetails(
            event: event,
            now: clock,
            onWatch: onWatch,
            onOpenLink: onOpenLink,
            image: image,
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:dvcr/features/home/domain/home_podcasts.dart';
import 'package:dvcr/features/home/presentation/home_providers.dart';
import 'package:dvcr/features/home/presentation/widgets/home_palette.dart';
import 'package:dvcr/features/home/presentation/widgets/home_shelf_widgets.dart';
import 'package:dvcr/features/home/presentation/widgets/home_theme.dart';
import 'package:dvcr/features/home/presentation/widgets/home_type.dart';
import 'package:dvcr/services/podcast_controller.dart';
import 'package:dvcr/widgets/dvcr_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

/// Ouvre « Nos podcasts » en page pleine qui monte du bas.
/// [onEditRendezVous] (admins) : bouton « ÉDITER » du prochain rendez-vous.
Future<void> openHomePodcastsPage(
  BuildContext context, {
  Future<void> Function(DateTime? current)? onEditRendezVous,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) =>
          HomePodcastsPage(onEditRendezVous: onEditRendezVous),
      transitionsBuilder: (_, anim, __, child) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        ),
        child: child,
      ),
    ),
  );
}

/// Prochain rendez-vous podcast, ex. « Prochain rendez-vous le 18 déc. 2026 · 20h30 ».
String formatPodcastRendezVous(DateTime date) =>
    'Prochain rendez-vous le ${DateFormat("d MMM yyyy · HH'h'mm", 'fr_FR').format(date)}';

/// Branche la vue sur [PodcastController] ; le flux RSS est chargé à
/// l’ouverture (plus au démarrage de l’app).
class HomePodcastsPage extends ConsumerStatefulWidget {
  final Future<void> Function(DateTime? current)? onEditRendezVous;

  const HomePodcastsPage({super.key, this.onEditRendezVous});

  @override
  ConsumerState<HomePodcastsPage> createState() => _HomePodcastsPageState();
}

class _HomePodcastsPageState extends ConsumerState<HomePodcastsPage> {
  @override
  void initState() {
    super.initState();
    final ctrl = PodcastController.instance;
    if (ctrl.episodes.isEmpty) unawaited(ctrl.fetchRss());
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = PodcastController.instance;
    final rendezVous =
        ref.watch(homeSectionsConfigProvider).asData?.value.podcastNextEventAt;
    final edit = widget.onEditRendezVous;
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        final current = ctrl.isLiveRadioMode ? null : ctrl.currentIndex;
        return HomePodcastsView(
          rows: buildHomePodcastRows(
            ctrl.episodes,
            currentIndex: current,
            isPlaying: ctrl.isPlaying,
          ),
          loading: ctrl.isLoading && ctrl.episodes.isEmpty,
          currentProgress: current == null ? 0 : ctrl.progress,
          miniPlayerVisible: ctrl.currentEpisode != null,
          onClose: () => Navigator.of(context).maybePop(),
          onRefresh: () => ctrl.fetchRss(force: true),
          onTapRow: (row) => ctrl.togglePlay(row.sourceIndex),
          subtitle:
              rendezVous == null ? null : formatPodcastRendezVous(rendezVous),
          onEditRendezVous: edit == null ? null : () => edit(rendezVous),
        );
      },
    );
  }
}

/// « NOS PODCASTS » — structure M8 « Nos news », canevas ivoire DVCR.
class HomePodcastsView extends StatelessWidget {
  final List<HomePodcastRow> rows;
  final bool loading;
  final double currentProgress;
  final bool miniPlayerVisible;
  final VoidCallback onClose;
  final Future<void> Function() onRefresh;
  final ValueChanged<HomePodcastRow> onTapRow;

  /// Prochain rendez-vous, sous le kicker.
  final String? subtitle;

  /// Admins seulement : édite le prochain rendez-vous.
  final VoidCallback? onEditRendezVous;

  const HomePodcastsView({
    super.key,
    required this.rows,
    required this.onClose,
    required this.onRefresh,
    required this.onTapRow,
    this.loading = false,
    this.currentProgress = 0,
    this.miniPlayerVisible = false,
    this.subtitle,
    this.onEditRendezVous,
  });

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    // Le mini-lecteur flottant de l’app passe au-dessus du bas de liste.
    final tail = pad.bottom + (miniPlayerVisible ? 120 : 24);
    return Scaffold(
      backgroundColor: HomeTheme.scaffold,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: pad.top + 14),
          Padding(
            padding: const EdgeInsets.fromLTRB(HomeTheme.gutter, 0, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'NOS PODCASTS',
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                      height: 1,
                      letterSpacing: 0.2,
                      color: homeInk,
                    ),
                  ),
                ),
                if (onEditRendezVous != null)
                  _EditRendezVousButton(onTap: onEditRendezVous!),
                IconButton(
                  onPressed: onClose,
                  tooltip: 'Fermer',
                  icon: const Icon(Icons.close_rounded, size: 28),
                  color: homeInk,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(HomeTheme.gutter, 0, 20, 10),
            child: Row(
              children: [
                Container(width: 22, height: 2, color: homeGold),
                const SizedBox(width: 8),
                Text(
                  rows.isEmpty
                      ? 'LE PODCAST DVCR'
                      : 'LE PODCAST DVCR · ${rows.length} ÉPISODE${rows.length > 1 ? 'S' : ''}',
                  style: HomeType.kicker,
                ),
              ],
            ),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(HomeTheme.gutter, 0, 20, 10),
              child: Text(subtitle!, style: HomeType.caption),
            ),
          Expanded(
            child: RefreshIndicator(
              color: HomeTheme.green,
              backgroundColor: HomeTheme.surface,
              onRefresh: onRefresh,
              child: _body(tail),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(double tail) {
    if (loading) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 120),
          Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: homeGreen,
              ),
            ),
          ),
        ],
      );
    }
    if (rows.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(32, 96, 32, 0),
        children: [
          const Icon(Icons.headphones_rounded, size: 40, color: homeGreen),
          const SizedBox(height: 14),
          Text(
            'Aucun épisode pour le moment',
            textAlign: TextAlign.center,
            style: HomeType.title,
          ),
          const SizedBox(height: 6),
          Text(
            'Le flux du podcast n’a pas pu être chargé. Vérifie ta connexion '
            'puis tire vers le bas pour réessayer.',
            textAlign: TextAlign.center,
            style: HomeType.caption,
          ),
        ],
      );
    }
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(top: 4, bottom: tail),
      itemCount: rows.length,
      separatorBuilder: (_, __) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: HomeTheme.gutter),
        child: ColoredBox(
          color: HomeTheme.hairline,
          child: SizedBox(height: 1, width: double.infinity),
        ),
      ),
      itemBuilder: (context, i) => _HomePodcastRowTile(
        row: rows[i],
        progress: rows[i].isCurrent ? currentProgress : 0,
        onTap: () => onTapRow(rows[i]),
      ),
    );
  }
}

class _EditRendezVousButton extends StatelessWidget {
  final VoidCallback onTap;

  const _EditRendezVousButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Éditer le prochain rendez-vous',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: homeGreen.withAlpha(14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: homeGreen.withAlpha(55)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.edit_calendar_rounded,
                  size: 14,
                  color: homeGreen,
                ),
                const SizedBox(width: 6),
                Text(
                  'ÉDITER',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: homeGreen,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomePodcastRowTile extends StatelessWidget {
  static const _thumb = 72.0;

  final HomePodcastRow row;
  final double progress;
  final VoidCallback onTap;

  const _HomePodcastRowTile({
    required this.row,
    required this.progress,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final current = row.isCurrent;
    final meta = [
      row.dateLabel,
      if (row.durationLabel.isNotEmpty) row.durationLabel,
    ].join('  ·  ');
    const fallback = HomeShelfAssetImage(
      'assets/images/IMG_0377.JPG',
      size: Size(_thumb, _thumb),
      alignment: Alignment(0.1, -0.3),
    );
    return Semantics(
      button: true,
      label: '${row.title}, ${row.dateLabel}'
          '${current ? (row.isPlaying ? ', en lecture' : ', en pause') : ''}',
      child: Material(
        color: current ? homeGreen.withAlpha(16) : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: HomeTheme.gutter,
              vertical: 12,
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: _thumb,
                    height: _thumb,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (row.thumbUrl == null)
                          fallback
                        else
                          DvcrNetworkImage(
                            row.thumbUrl!,
                            fit: BoxFit.cover,
                            cacheWidth: dvcrImageCacheWidth(
                              context,
                              _thumb,
                              max: 256,
                            ),
                            errorBuilder: (_, __, ___) => fallback,
                          ),
                        if (current)
                          ColoredBox(
                            color: homeGreenDeep.withAlpha(120),
                            child: Icon(
                              row.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        current
                            ? (row.isPlaying ? 'EN COURS' : 'EN PAUSE')
                            : row.tag,
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.3,
                          color: current ? homeGold : homeGreenBright,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        row.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.28,
                          color: current ? homeGreen : homeText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        meta,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          // Seul Inter-Italic (400) est embarqué.
                          fontWeight: FontWeight.w400,
                          fontStyle: FontStyle.italic,
                          color: homeMutedText,
                        ),
                      ),
                      if (current && progress > 0) ...[
                        const SizedBox(height: 7),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(2),
                          child: LinearProgressIndicator(
                            value: progress.clamp(0.0, 1.0),
                            minHeight: 3,
                            color: homeGreen,
                            backgroundColor: homeHairline,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

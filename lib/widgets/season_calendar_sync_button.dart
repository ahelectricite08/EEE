import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';

import '../services/favorite_season_calendar.dart';
import '../services/favorite_team_calendar_service.dart';
import '../services/user_preferences_service.dart';
import 'dvcr_toast.dart';
import 'favorite_team_picker_sheet.dart';

const _seasonCalendarCaption = 'Sur le calendrier de ton téléphone';

/// Après un refus : dialogue avec un bouton qui ouvre les réglages du téléphone.
Future<void> showSeasonCalendarAccessDialog(BuildContext context) async {
  final open = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFFFFFDF8),
      title: Text(
        'Accès au calendrier',
        style: GoogleFonts.inter(fontWeight: FontWeight.w800, fontSize: 18),
      ),
      content: Text(
        'Les matchs ne peuvent pas être ajoutés sans cette autorisation.',
        style: GoogleFonts.inter(fontWeight: FontWeight.w500, height: 1.35),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(
            'Fermer',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(
            'Ouvrir les réglages',
            style: GoogleFonts.inter(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
  if (open == true) await openAppSettings();
}

/// « Ajouter la saison au calendrier » / « Mettre à jour le calendrier ».
/// Sans équipe favorite, le tap ouvre le choix puis synchronise.
class SeasonCalendarSyncButton extends StatefulWidget {
  const SeasonCalendarSyncButton({
    super.key,
    required this.team,
    this.accent = const Color(0xFF167A5F),
    this.surface = const Color(0xFFFFFDF8),
  });

  final String? team;
  final Color accent;
  final Color surface;

  @override
  State<SeasonCalendarSyncButton> createState() =>
      _SeasonCalendarSyncButtonState();
}

class _SeasonCalendarSyncButtonState extends State<SeasonCalendarSyncButton> {
  bool _busy = false;
  bool _writing = false;
  bool _synced = false;
  bool _needsUpdate = false;
  String? _syncedFor;

  @override
  void initState() {
    super.initState();
    _loadSynced(widget.team);
  }

  @override
  void didUpdateWidget(covariant SeasonCalendarSyncButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.team != widget.team) _loadSynced(widget.team);
  }

  Future<void> _loadSynced(String? team) async {
    final key = team?.trim();
    _syncedFor = key;
    if (key == null || key.isEmpty) {
      _applySyncState(synced: false, needsUpdate: false);
      return;
    }
    try {
      final synced = await FavoriteTeamCalendarService.hasSynced(key);
      if (!mounted || _syncedFor != key) return;
      var needsUpdate = false;
      if (synced) {
        needsUpdate = await FavoriteTeamCalendarService.needsDeviceUpdate(
          favoriteTeam: key,
        );
        if (!mounted || _syncedFor != key) return;
      }
      _applySyncState(synced: synced, needsUpdate: needsUpdate);
    } catch (_) {
      if (mounted && _syncedFor == key) {
        _applySyncState(synced: false, needsUpdate: false);
      }
    }
  }

  void _applySyncState({required bool synced, required bool needsUpdate}) {
    if (!mounted) return;
    if (_synced == synced && _needsUpdate == needsUpdate) return;
    setState(() {
      _synced = synced;
      _needsUpdate = needsUpdate;
    });
  }

  void _snack(String message, {DvcrToastVariant variant = DvcrToastVariant.info}) {
    if (!mounted) return;
    showDvcrToast(context, message, variant: variant);
  }

  Future<String?> _ensureTeam() async {
    final current = widget.team?.trim();
    if (current != null && current.isNotEmpty) return current;
    final picked = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: widget.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FavoriteTeamPickerSheet(
        current: UserPreferencesService.instance.favoriteTeam,
      ),
    );
    final team = picked?.trim() ?? '';
    if (!mounted || team.isEmpty) return null;
    await UserPreferencesService.instance.setFavoriteTeam(team);
    return team;
  }

  Future<void> _onTap() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final access = await FavoriteTeamCalendarService.requestAccess();
      if (!mounted) return;
      if (access == SeasonCalendarAccess.denied) {
        setState(() => _busy = false);
        await showSeasonCalendarAccessDialog(context);
        return;
      }
      if (access != SeasonCalendarAccess.granted) {
        _snack('Le calendrier du téléphone n’est pas dispo sur le web.');
        return;
      }
      final team = await _ensureTeam();
      if (team == null || !mounted) return;
      setState(() => _writing = true);
      final outcome =
          await FavoriteTeamCalendarService.syncToDevice(favoriteTeam: team);
      if (!mounted) return;
      if (outcome.status == FavoriteTeamCalendarStatus.permissionDenied) {
        await showSeasonCalendarAccessDialog(context);
        return;
      }
      _snack(
        FavoriteTeamCalendarService.userMessage(outcome),
        variant: outcome.status == FavoriteTeamCalendarStatus.synced
            ? DvcrToastVariant.success
            : DvcrToastVariant.info,
      );
      if (outcome.status == FavoriteTeamCalendarStatus.synced) {
        setState(() {
          _synced = true;
          _needsUpdate = false;
        });
      }
    } catch (_) {
      if (mounted) {
        _snack(
          'Impossible d’ajouter au calendrier.',
          variant: DvcrToastVariant.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _writing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final team = widget.team?.trim();
    final hasTeam = team != null && team.isNotEmpty;
    final update = hasTeam && _synced;
    final label = update
        ? 'Mettre à jour le calendrier'
        : 'Ajouter la saison au calendrier';
    final caption = _writing
        ? 'Ajout en cours…'
        : (update && _needsUpdate
            ? FavoriteTeamCalendarService.changedAttentionMessage
            : _seasonCalendarCaption);
    const onButton = Color(0xFFFFFDF8);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: widget.accent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: _busy ? null : _onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(
                  update && _needsUpdate
                      ? Icons.warning_amber_rounded
                      : Icons.calendar_month_rounded,
                  size: 18,
                  color: onButton,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: onButton,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        caption,
                        maxLines: update && _needsUpdate ? 2 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: onButton.withValues(alpha: 0.82),
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_writing)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: onButton,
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

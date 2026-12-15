import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/favorite_season_calendar.dart';
import '../../services/favorite_team_calendar_service.dart';
import '../../services/user_preferences_service.dart';
import '../../widgets/favorite_team_picker_sheet.dart';
import '../../widgets/season_calendar_sync_button.dart';
import 'profile_palette.dart';
import 'profile_shell_widgets.dart';

/// Ligne Profil : tous les matchs de l’équipe favorite → calendrier téléphone.
class FavoriteTeamCalendarRow extends StatefulWidget {
  const FavoriteTeamCalendarRow({super.key});

  @override
  State<FavoriteTeamCalendarRow> createState() =>
      _FavoriteTeamCalendarRowState();
}

class _FavoriteTeamCalendarRowState extends State<FavoriteTeamCalendarRow> {
  bool _busy = false;
  bool _synced = false;
  bool _needsUpdate = false;
  String? _syncedFor;

  @override
  void initState() {
    super.initState();
    _loadSynced(UserPreferencesService.instance.favoriteTeam);
  }

  Future<void> _loadSynced(String? team) async {
    final key = FavoriteTeamCalendarService.normalizedFavoriteTeam(team);
    _syncedFor = key;
    if (key == null) {
      if (mounted && (_synced || _needsUpdate)) {
        setState(() {
          _synced = false;
          _needsUpdate = false;
        });
      }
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
      if (_synced == synced && _needsUpdate == needsUpdate) return;
      setState(() {
        _synced = synced;
        _needsUpdate = needsUpdate;
      });
    } catch (_) {}
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Future<String?> _pickFavoriteTeam() async {
    if (FirebaseAuth.instance.currentUser == null) {
      _snack('Connecte-toi pour choisir ton équipe favorite.');
      return null;
    }
    if (!mounted) return null;

    final picked = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: profileSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FavoriteTeamPickerSheet(
        current: UserPreferencesService.instance.favoriteTeam,
      ),
    );
    if (!mounted || picked == null) return null;

    final v = picked.trim();
    if (v.isEmpty) return null;
    await UserPreferencesService.instance.setFavoriteTeam(v);
    return v;
  }

  Future<void> _onTap() async {
    if (_busy || kIsWeb) return;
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
      final team = FavoriteTeamCalendarService.normalizedFavoriteTeam(
            UserPreferencesService.instance.favoriteTeam,
          ) ??
          await _pickFavoriteTeam();
      if (team == null || !mounted) return;

      final outcome = await FavoriteTeamCalendarService.syncToDevice(
        favoriteTeam: team,
      );
      if (!mounted) return;
      if (outcome.status == FavoriteTeamCalendarStatus.permissionDenied) {
        await showSeasonCalendarAccessDialog(context);
        return;
      }
      if (outcome.status == FavoriteTeamCalendarStatus.synced) {
        setState(() {
          _synced = true;
          _needsUpdate = false;
        });
      }
      _snack(FavoriteTeamCalendarService.userMessage(outcome));
    } catch (_) {
      if (mounted) _snack('Impossible d’ajouter au calendrier.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) return const SizedBox.shrink();

    return ListenableBuilder(
      listenable: UserPreferencesService.instance,
      builder: (context, _) {
        final team = FavoriteTeamCalendarService.normalizedFavoriteTeam(
          UserPreferencesService.instance.favoriteTeam,
        );
        if (_syncedFor != team) {
          final next = team;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _syncedFor != next) _loadSynced(next);
          });
        }
        final warn = team != null && _synced && _needsUpdate;
        final subtitle = _busy
            ? 'Ajout en cours…'
            : (warn
                ? FavoriteTeamCalendarService.changedAttentionMessage
                : 'Sur le calendrier de ton téléphone');
        return ProfileActionRow(
          icon: warn
              ? Icons.warning_amber_rounded
              : Icons.event_available_rounded,
          title: team != null && _synced
              ? 'Mettre à jour le calendrier'
              : 'Ajouter la saison au calendrier',
          subtitle: subtitle,
          onTap: _onTap,
        );
      },
    );
  }
}

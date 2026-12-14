import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/official_sedan_lineup_draft.dart';
import '../models/sedan_squad.dart';
import '../screens/home/home_palette.dart';
import 'xi_mini_pitch.dart';

/// Enregistre le joueur dans `app_config/sedan_squad` (option du dialogue).
typedef SaveGuestToSquad = Future<void> Function({
  required String name,
  int? number,
  String? position,
});

/// Picker staff : tape l’effectif pour poser le XI, puis le banc.
class OfficialSedanLineupPicker extends StatefulWidget {
  final SedanSquad squad;
  final OfficialSedanLineupDraft draft;
  final VoidCallback onChanged;
  final VoidCallback? onFinishBench;
  final SaveGuestToSquad? onSaveToSquad;

  const OfficialSedanLineupPicker({
    super.key,
    required this.squad,
    required this.draft,
    required this.onChanged,
    this.onFinishBench,
    this.onSaveToSquad,
  });

  @override
  State<OfficialSedanLineupPicker> createState() =>
      _OfficialSedanLineupPickerState();
}

class _OfficialSedanLineupPickerState extends State<OfficialSedanLineupPicker> {
  final _filterCtrl = TextEditingController();
  String _query = '';

  OfficialSedanLineupDraft get _draft => widget.draft;

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  void _notify() {
    setState(() {});
    widget.onChanged();
  }

  void _tap(SedanSquadPlayer player) {
    if (_draft.tapPlayer(player)) _notify();
  }

  Future<void> _addGuest() async {
    final draft = _draft;
    final toBench = draft.xiComplete;
    final request = await showDialog<_GuestRequest>(
      context: context,
      builder: (ctx) => _GuestPlayerDialog(
        toBench: toBench,
        offerSquadSave: widget.onSaveToSquad != null,
      ),
    );
    if (request == null || !mounted) return;

    final name = request.name.trim();
    if (draft.containsName(name, widget.squad)) {
      _snack('Ce joueur est déjà dans la compo.');
      return;
    }
    final known = widget.squad.playerByExactName(name);
    if (known != null) {
      final onBench = draft.xiComplete;
      if (draft.tapPlayer(known)) {
        _notify();
        _snack(
          onBench
              ? 'Déjà dans l’effectif — ajouté au banc (XI complet).'
              : 'Déjà dans l’effectif — ajouté au XI.',
        );
      } else {
        _snack('Déjà dans l’effectif. Le XI et le banc sont pleins.');
      }
      return;
    }

    final added = draft.addManualPlayer(
      name: name,
      number: request.number,
      position: request.position,
      squad: widget.squad,
    );
    if (!added) {
      _snack('Impossible de l’ajouter : la compo est pleine.');
      return;
    }
    _notify();

    if (!request.addToSquad || widget.onSaveToSquad == null) return;
    try {
      await widget.onSaveToSquad!(
        name: name,
        number: request.number,
        position: request.position,
      );
      if (!mounted) return;
      _snack('Ajouté à l’effectif CSSA.');
    } catch (_) {
      if (!mounted) return;
      _snack('Dans la compo de ce match. Effectif non enregistré.');
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    final onBench = draft.phase == OfficialSedanLineupPhase.bench;
    final groups = <(String, List<SedanSquadPlayer>)>[];
    final q = _query;
    for (final group in widget.squad.groupedByPosition()) {
      final filtered = group.$2.where((p) {
        if (q.isEmpty) return true;
        return p.displayLabel.toLowerCase().contains(q) ||
            p.name.toLowerCase().contains(q);
      }).toList();
      if (filtered.isNotEmpty) groups.add((group.$1, filtered));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PhaseBanner(
          title: onBench ? 'Sélectionne les remplaçants' : 'Compose le XI',
          count: onBench ? draft.benchCount : draft.xiCount,
          max: onBench
              ? OfficialSedanLineupDraft.benchMax
              : OfficialSedanLineupDraft.xiSize,
          hint: onBench
              ? 'Tape les joueurs restants pour le banc. Pas besoin de tout remplir.'
              : 'Tape les joueurs un par un. À 11, on passe au banc.',
        ),
        const SizedBox(height: 4),
        _GuestAddButton(
          blocked: draft.xiComplete && draft.benchFull,
          toBench: draft.xiComplete,
          onPressed: _addGuest,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            TextButton(
              onPressed: () {
                draft.resetXi();
                _notify();
              },
              style: TextButton.styleFrom(
                foregroundColor: homeMutedText,
                visualDensity: VisualDensity.compact,
              ),
              child: Text(
                'Recommencer le XI',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Spacer(),
            if (onBench)
              TextButton(
                onPressed: () {
                  draft.resetAll();
                  _notify();
                },
                style: TextButton.styleFrom(
                  foregroundColor: homeMutedText,
                  visualDensity: VisualDensity.compact,
                ),
                child: Text(
                  'Tout effacer',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        if (draft.starterIds.isNotEmpty) ...[
          Text(
            'TITULAIRES',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: homeMutedText,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          _PickedWrap(
            ids: draft.starterIds,
            squad: widget.squad,
            cached: draft.cachedLineupNames,
            accent: homeGreen,
            onRemove: (id) {
              final player = widget.squad.byId(id);
              if (player == null) {
                draft.removePicked(id);
                _notify();
                return;
              }
              _tap(player);
            },
          ),
          const SizedBox(height: 10),
        ],
        if (draft.unmatchedStarters.isNotEmpty)
          _UnmatchedChips(
            label: 'Noms hors effectif (titulaires)',
            names: draft.unmatchedStarters,
            onDismiss: (name) {
              draft.dismissUnmatchedStarter(name);
              _notify();
            },
          ),
        if (onBench &&
            (draft.benchIds.isNotEmpty || draft.unmatchedBench.isNotEmpty)) ...[
          Text(
            'REMPLAÇANTS',
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: homeMutedText,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 6),
          _PickedWrap(
            ids: draft.benchIds,
            squad: widget.squad,
            cached: draft.cachedLineupNames,
            accent: homeGreenBright,
            onRemove: (id) {
              final player = widget.squad.byId(id);
              if (player == null) {
                draft.removePicked(id);
                _notify();
                return;
              }
              _tap(player);
            },
          ),
          const SizedBox(height: 8),
        ],
        if (draft.unmatchedBench.isNotEmpty)
          _UnmatchedChips(
            label: 'Noms hors effectif (banc)',
            names: draft.unmatchedBench,
            onDismiss: (name) {
              draft.dismissUnmatchedBench(name);
              _notify();
            },
          ),
        TextField(
          controller: _filterCtrl,
          onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          style: GoogleFonts.inter(fontSize: 13, color: homeText),
          decoration: InputDecoration(
            hintText: 'Filtrer l’effectif…',
            hintStyle: GoogleFonts.inter(color: homeMutedText, fontSize: 13),
            prefixIcon: const Icon(Icons.search_rounded, color: homeMutedText),
            isDense: true,
            filled: true,
            fillColor: homeSurfaceMuted,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: homeBorder),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Aucun joueur pour ce filtre.',
              style: GoogleFonts.inter(fontSize: 13, color: homeMutedText),
            ),
          )
        else
          for (final group in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 10, 0, 4),
              child: Text(
                group.$1.toUpperCase(),
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: homeGreen,
                ),
              ),
            ),
            for (final player in group.$2)
              _OfficialSquadPlayerLine(
                player: player,
                role: draft.isStarter(player.id)
                    ? _PickRole.xi
                    : draft.isBench(player.id)
                        ? _PickRole.bench
                        : _PickRole.none,
                dimmed: !draft.isPicked(player.id) &&
                    (draft.remainingXiLocked || draft.remainingBenchLocked),
                onTap: () => _tap(player),
              ),
          ],
        if (onBench) ...[
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: widget.onFinishBench,
              style: OutlinedButton.styleFrom(
                foregroundColor: homeGreen,
                side: const BorderSide(color: homeGreen),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Terminer le banc',
                style: GoogleFonts.inter(fontWeight: FontWeight.w800),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Ensuite tu saisis l’adversaire à la main, puis Enregistrer.',
            style: GoogleFonts.inter(fontSize: 11, color: homeMutedText),
          ),
        ],
      ],
    );
  }
}

class _PhaseBanner extends StatelessWidget {
  final String title;
  final String hint;
  final int count;
  final int max;

  const _PhaseBanner({
    required this.title,
    required this.hint,
    required this.count,
    required this.max,
  });

  @override
  Widget build(BuildContext context) {
    final full = count >= max;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: homeSurfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: full ? homeGreen.withAlpha(120) : homeBorder,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: homeText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: homeMutedText,
                    height: 1.25,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '$count/$max',
                key: const Key('official-sedan-counter'),
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  color: homeGreen,
                ),
              ),
              Text(
                full ? 'Complet' : 'sélectionné${count > 1 ? 's' : ''}',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: homeMutedText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PickedWrap extends StatelessWidget {
  final List<String> ids;
  final SedanSquad squad;
  final Map<String, String> cached;
  final Color accent;
  final ValueChanged<String> onRemove;

  const _PickedWrap({
    required this.ids,
    required this.squad,
    required this.cached,
    required this.accent,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final id in ids)
          InputChip(
            visualDensity: VisualDensity.compact,
            backgroundColor: accent.withAlpha(24),
            side: BorderSide(color: accent.withAlpha(80)),
            avatar: SedanPlayerFace(
              player: squad.byId(id) ??
                  SedanSquad.placeholderFromLabel(cached[id] ?? ''),
              size: 22,
              occupied: true,
              selected: true,
              background: homeSurface,
              foreground: homeText,
              border: accent,
            ),
            label: Text(
              squad.byId(id)?.lineupName ?? cached[id] ?? id,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: homeText,
              ),
            ),
            onDeleted: () => onRemove(id),
          ),
      ],
    );
  }
}

class _UnmatchedChips extends StatelessWidget {
  final String label;
  final List<String> names;
  final ValueChanged<String> onDismiss;

  const _UnmatchedChips({
    required this.label,
    required this.names,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: homeMutedText,
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final name in names)
                InputChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    name,
                    style: GoogleFonts.inter(fontSize: 11, color: homeText),
                  ),
                  onDeleted: () => onDismiss(name),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _PickRole { none, xi, bench }

class _OfficialSquadPlayerLine extends StatelessWidget {
  final SedanSquadPlayer player;
  final _PickRole role;
  final bool dimmed;
  final VoidCallback onTap;

  const _OfficialSquadPlayerLine({
    required this.player,
    required this.role,
    required this.dimmed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selected = role != _PickRole.none;
    final accent = role == _PickRole.bench ? homeGreenBright : homeGreen;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('official-sedan-${player.id}'),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            color: selected ? accent.withAlpha(22) : Colors.transparent,
            border: Border(
              left: BorderSide(
                color: selected ? accent : Colors.transparent,
                width: 3,
              ),
              bottom: const BorderSide(color: homeHairline),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(9, 8, 8, 8),
          child: Row(
            children: [
              SedanPlayerFace(
                player: player,
                size: 32,
                occupied: true,
                selected: selected,
                background: homeSurfaceMuted,
                foreground: dimmed ? homeMutedText : homeText,
                border: selected ? accent : homeBorder,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  player.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: dimmed ? homeMutedText : homeText,
                  ),
                ),
              ),
              if (player.position != null) ...[
                const SizedBox(width: 8),
                Text(
                  player.position!.toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: homeMutedText,
                  ),
                ),
              ],
              const SizedBox(width: 10),
              _RoleMark(role: role),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleMark extends StatelessWidget {
  final _PickRole role;

  const _RoleMark({required this.role});

  @override
  Widget build(BuildContext context) {
    if (role == _PickRole.none) {
      return Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          border: Border.all(color: homeBorder),
        ),
      );
    }
    final bench = role == _PickRole.bench;
    return Container(
      width: 18,
      height: 18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bench ? homeGreenBright : homeGreen,
      ),
      child: Icon(
        Icons.check_rounded,
        size: 13,
        color: Colors.white.withAlpha(230),
      ),
    );
  }
}

class _GuestAddButton extends StatelessWidget {
  final bool blocked;
  final bool toBench;
  final VoidCallback onPressed;

  const _GuestAddButton({
    required this.blocked,
    required this.toBench,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final hint = blocked
        ? 'XI et banc complets — retire un joueur pour en ajouter un.'
        : toBench
            ? 'Oublié dans l’effectif : le XI est complet, il ira sur le banc.'
            : 'Oublié dans l’effectif ? Nom et numéro, il entre dans le XI.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          key: const Key('official-sedan-guest'),
          onPressed: blocked ? null : onPressed,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: Text(
            'Joueur hors effectif',
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          style: TextButton.styleFrom(
            foregroundColor: homeGreen,
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Text(
            hint,
            style: GoogleFonts.inter(
              fontSize: 11,
              color: homeMutedText,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _GuestRequest {
  final String name;
  final int? number;
  final String? position;
  final bool addToSquad;

  const _GuestRequest({
    required this.name,
    required this.number,
    required this.position,
    required this.addToSquad,
  });
}

class _GuestPlayerDialog extends StatefulWidget {
  final bool toBench;
  final bool offerSquadSave;

  const _GuestPlayerDialog({
    required this.toBench,
    required this.offerSquadSave,
  });

  @override
  State<_GuestPlayerDialog> createState() => _GuestPlayerDialogState();
}

class _GuestPlayerDialogState extends State<_GuestPlayerDialog> {
  final _nameCtrl = TextEditingController();
  final _numberCtrl = TextEditingController();
  String? _position;
  bool _addToSquad = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _numberCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Indique le nom du joueur.');
      return;
    }
    final parsed = int.tryParse(_numberCtrl.text.trim());
    final number = (parsed != null && parsed > 0) ? parsed : null;
    Navigator.pop(
      context,
      _GuestRequest(
        name: name,
        number: number,
        position: _position,
        addToSquad: _addToSquad,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final action = widget.toBench ? 'Ajouter au banc' : 'Ajouter au XI';
    return AlertDialog(
      backgroundColor: homeSurface,
      title: Text(
        'Joueur hors effectif',
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w800,
          color: homeText,
          fontSize: 18,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.toBench
                  ? 'Il n’est pas dans la liste. Le XI est déjà à 11 : il entre sur le banc de ce match.'
                  : 'Il n’est pas dans la liste. Il entre dans le XI de ce match, sans modifier l’effectif.',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: homeMutedText,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('official-sedan-guest-name'),
              controller: _nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              style: GoogleFonts.inter(
                color: homeText,
                fontWeight: FontWeight.w700,
              ),
              decoration: _field('Nom'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('official-sedan-guest-number'),
              controller: _numberCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: GoogleFonts.inter(
                color: homeText,
                fontWeight: FontWeight.w700,
              ),
              decoration: _field('Numéro (optionnel)'),
            ),
            const SizedBox(height: 12),
            Text(
              'POSTE (OPTIONNEL)',
              style: GoogleFonts.inter(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: homeMutedText,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final pos in SedanSquadPositions.order)
                  ChoiceChip(
                    label: Text(
                      pos,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _position == pos ? Colors.white : homeText,
                      ),
                    ),
                    selected: _position == pos,
                    selectedColor: homeGreen,
                    backgroundColor: homeSurfaceMuted,
                    side: const BorderSide(color: homeBorder),
                    visualDensity: VisualDensity.compact,
                    onSelected: (selected) {
                      setState(() => _position = selected ? pos : null);
                    },
                  ),
              ],
            ),
            if (widget.offerSquadSave) ...[
              const SizedBox(height: 8),
              CheckboxListTile(
                key: const Key('official-sedan-guest-squad'),
                value: _addToSquad,
                onChanged: (v) => setState(() => _addToSquad = v ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                activeColor: homeGreen,
                title: Text(
                  'Aussi ajouter à l’effectif',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: homeText,
                  ),
                ),
                subtitle: Text(
                  'Pour les prochains matchs. Sinon, seulement cette compo.',
                  style: GoogleFonts.inter(fontSize: 11, color: homeMutedText),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: homeRed,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Annuler',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w700,
              color: homeMutedText,
            ),
          ),
        ),
        FilledButton(
          key: const Key('official-sedan-guest-confirm'),
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: homeGreen),
          child: Text(
            action,
            style: GoogleFonts.inter(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  InputDecoration _field(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: GoogleFonts.inter(color: homeMutedText, fontSize: 13),
      isDense: true,
      filled: true,
      fillColor: homeSurfaceMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: homeBorder),
      ),
    );
  }
}

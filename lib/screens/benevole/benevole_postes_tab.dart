import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../models/benevole_skill_catalog.dart';
import '../../navigation/main_shell_insets.dart';
import '../../services/benevole_availability_service.dart';
import '../profile/profile_palette.dart';

/// Onglet Postes — ce que le bénévole sait faire, y compris Technicien polyvalent.
class BenevolePostesTab extends StatefulWidget {
  const BenevolePostesTab({super.key});

  @override
  State<BenevolePostesTab> createState() => _BenevolePostesTabState();
}

class _BenevolePostesTabState extends State<BenevolePostesTab> {
  Set<String> _picked = {};
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _saved;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final postes = await BenevoleAvailabilityService.instance.loadMyPostes();
      if (!mounted) return;
      setState(() {
        _picked = postes.toSet();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = BenevoleAvailabilityService.friendlyError(e);
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _saved = null;
    });
    try {
      await BenevoleAvailabilityService.instance.savePostes(_picked.toList());
      if (!mounted) return;
      setState(() => _saved = 'Postes enregistrés.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = BenevoleAvailabilityService.friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: profileGreen, strokeWidth: 2),
      );
    }
    if (_error != null && _picked.isEmpty && !_saving) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: profileMutedText,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              TextButton(onPressed: _reload, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MainShellInsets.tabScrollTail(context, extra: 8),
      ),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: profilePaper(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Mes postes',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: profileText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Coche ce que tu sais faire. Tes vœux sur un match ne proposeront que ça.',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: profileMutedText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
              for (final category in BenevoleSkillCatalog.categories()) ...[
                Text(
                  category,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: profileGreen,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final skill in BenevoleSkillCatalog.inCategory(category))
                      FilterChip(
                        label: Text(skill.name),
                        selected: _picked.contains(skill.name),
                        onSelected: _saving
                            ? null
                            : (on) {
                                setState(() {
                                  _saved = null;
                                  if (on) {
                                    _picked.add(skill.name);
                                  } else {
                                    _picked.remove(skill.name);
                                  }
                                });
                              },
                        selectedColor: profileGreen.withValues(alpha: 0.18),
                        checkmarkColor: profileGreen,
                        labelStyle: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: profileText,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _error!,
                    style: GoogleFonts.inter(fontSize: 12, color: profileRed),
                  ),
                ),
              if (_saved != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _saved!,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: profileGreen,
                    ),
                  ),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: profileGreen,
                  foregroundColor: profileSurface,
                ),
                child: Text(_saving ? 'Enregistrement…' : 'Enregistrer mes postes'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

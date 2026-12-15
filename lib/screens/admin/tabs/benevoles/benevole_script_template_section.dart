import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

import '../../../../models/benevole_script_template.dart';
import '../../../../services/benevole_desk_link.dart';
import '../../admin_form_widgets.dart';
import '../../admin_module_colors.dart';
import '../../admin_palette.dart';

/// Admin — modèle du script jour de match (Firestore override).
class BenevoleScriptTemplateSection extends StatefulWidget {
  const BenevoleScriptTemplateSection({super.key});

  @override
  State<BenevoleScriptTemplateSection> createState() =>
      _BenevoleScriptTemplateSectionState();
}

class _BenevoleScriptTemplateSectionState
    extends State<BenevoleScriptTemplateSection> {
  final _titleCtrl = TextEditingController();
  final _introCtrl = TextEditingController();
  final _globalCtrl = TextEditingController();
  final _sectionsCtrl = TextEditingController();
  bool _overrideSections = false;
  bool _loading = true;
  bool _saving = false;

  DocumentReference<Map<String, dynamic>> get _ref => FirebaseFirestore.instance
      .collection('app_config')
      .doc(BenevoleScriptTemplate.firestoreDocId);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _introCtrl.dispose();
    _globalCtrl.dispose();
    _sectionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final snap = await _ref.get();
      final tpl = BenevoleScriptTemplate.fromMap(snap.data());
      if (!mounted) return;
      setState(() {
        _titleCtrl.text = tpl.documentTitle;
        _introCtrl.text = tpl.introNotes.join('\n');
        _globalCtrl.text = tpl.globalNotes.join('\n');
        _overrideSections = tpl.overrideSections;
        _sectionsCtrl.text = tpl.sections == null
            ? ''
            : const JsonEncoder.withIndent('  ').convert(tpl.sections);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _toast('Lecture modèle : $e', error: true);
    }
  }

  List<String> _lines(String raw) => raw
      .split(RegExp(r'\r?\n'))
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .take(40)
      .toList();

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      List<Map<String, dynamic>>? sections;
      if (_overrideSections) {
        final raw = _sectionsCtrl.text.trim();
        if (raw.isEmpty) {
          throw Exception('JSON des sections requis si le remplacement est coché.');
        }
        final decoded = jsonDecode(raw);
        if (decoded is! List) {
          throw Exception('Les sections doivent être un tableau JSON.');
        }
        sections = decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
      final tpl = BenevoleScriptTemplate(
        documentTitle: _titleCtrl.text.trim(),
        introNotes: _lines(_introCtrl.text),
        globalNotes: _lines(_globalCtrl.text),
        overrideSections: _overrideSections,
        sections: sections,
      );
      final payload = {
        ...tpl.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': FirebaseAuth.instance.currentUser?.uid,
      };
      if (!_overrideSections) {
        payload['sections'] = FieldValue.delete();
      }
      await _ref.set(payload, SetOptions(merge: true));
      if (!mounted) return;
      _toast(
        'Modèle enregistré. Régénère un événement (bureau) pour l’appliquer.',
      );
    } catch (e) {
      if (!mounted) return;
      _toast('Enregistrement : $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _loadBuiltin() async {
    setState(() => _saving = true);
    try {
      final uri = Uri.parse(
        '${BenevoleDeskLink.manageUrl}/script-template-default.json',
      );
      final res = await http.get(uri);
      if (res.statusCode != 200) {
        throw Exception('Modèle intégré indisponible (${res.statusCode})');
      }
      final data = jsonDecode(res.body);
      if (data is! Map) throw Exception('JSON invalide');
      final tpl = BenevoleScriptTemplate.fromMap(
        Map<String, dynamic>.from(data),
      );
      if (!mounted) return;
      setState(() {
        _titleCtrl.text = tpl.documentTitle;
        _introCtrl.text = tpl.introNotes.join('\n');
        _overrideSections = true;
        _sectionsCtrl.text = tpl.sections == null
            ? ''
            : const JsonEncoder.withIndent('  ').convert(tpl.sections);
      });
      _toast('Modèle intégré collé — enregistre pour l’activer.');
    } catch (e) {
      if (!mounted) return;
      _toast('Chargement : $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: adminCard,
        title: Text(
          'Revenir au modèle intégré ?',
          style: GoogleFonts.inter(color: adminTextPrimary, fontSize: 14),
        ),
        content: Text(
          'Supprime la surcharge Firestore. Les prochains scripts utilisent le modèle code.',
          style: GoogleFonts.inter(fontSize: 12, color: adminGrey),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('ANNULER', style: GoogleFonts.inter(color: adminGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'RÉINITIALISER',
              style: GoogleFonts.inter(
                color: adminRed,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      await _ref.delete();
      if (!mounted) return;
      setState(() {
        _titleCtrl.clear();
        _introCtrl.clear();
        _globalCtrl.clear();
        _sectionsCtrl.clear();
        _overrideSections = false;
      });
      _toast('Modèle intégré rétabli.');
    } catch (e) {
      if (!mounted) return;
      _toast('Réinit : $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.inter()),
        backgroundColor: error ? adminRed : adminGreen.withAlpha(230),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator(color: adminGold)),
      );
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: adminSurface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: adminBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Personnalise le script auto (titre, consignes, postes). '
            'Match, météo et équipe restent dynamiques. '
            'Après enregistrement : ouvre un événement dans le bureau des dispos '
            'et utilise « Régénérer + notif Script modifié » (section Affectation) pour les concernés.',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: adminGrey,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          AdminField(
            ctrl: _titleCtrl,
            label: 'Titre H1 du script',
            hint: BenevoleScriptTemplate.defaultDocumentTitle,
            accent: AdminModuleColors.communaute,
          ),
          const SizedBox(height: 8),
          AdminField(
            ctrl: _introCtrl,
            label: 'Consignes d’intro (une ligne = une consigne)',
            maxLines: 5,
            accent: AdminModuleColors.communaute,
          ),
          const SizedBox(height: 8),
          AdminField(
            ctrl: _globalCtrl,
            label: 'Notes supplémentaires (toujours ajoutées)',
            maxLines: 3,
            accent: AdminModuleColors.communaute,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Remplacer les consignes de postes (JSON)',
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: adminTextPrimary,
              ),
            ),
            value: _overrideSections,
            activeThumbColor: AdminModuleColors.communaute,
            onChanged: (v) => setState(() => _overrideSections = v),
          ),
          if (_overrideSections) ...[
            AdminField(
              ctrl: _sectionsCtrl,
              label: 'Sections postes (JSON)',
              maxLines: 12,
              accent: AdminModuleColors.communaute,
            ),
            const SizedBox(height: 8),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AdminModuleColors.communaute,
                  foregroundColor: Colors.white,
                ),
                child: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        'ENREGISTRER',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
              ),
              OutlinedButton(
                onPressed: _saving ? null : _loadBuiltin,
                child: Text(
                  'Charger modèle intégré',
                  style: GoogleFonts.inter(fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: _saving ? null : _reset,
                child: Text(
                  'Réinitialiser',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: adminRed,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

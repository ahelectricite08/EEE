import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../firebase_options.dart';
import '../../../../services/helloasso_adhesion_service.dart';
import '../../../../utils/pick_image_bytes.dart';
import '../../../../widgets/adhesion_banner.dart';
import '../../../../widgets/adhesion_splash.dart';
import '../../../../widgets/dvcr_network_image.dart';
import '../../admin_form_widgets.dart';
import '../../admin_palette.dart';
import '../../admin_module_colors.dart';

/// Admin — bandeau adhésion, URL HelloAsso, tracking UTM, stats clics.
class AdhesionBannerAdminSection extends StatefulWidget {
  const AdhesionBannerAdminSection({super.key});

  @override
  State<AdhesionBannerAdminSection> createState() =>
      _AdhesionBannerAdminSectionState();
}

class _AdhesionBannerAdminSectionState extends State<AdhesionBannerAdminSection> {
  final _urlCtrl = TextEditingController();
  final _supportUrlCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _subtitleCtrl = TextEditingController();
  final _ctaCtrl = TextEditingController();
  final _supportTitleCtrl = TextEditingController();
  final _supportSubtitleCtrl = TextEditingController();
  final _supportCtaCtrl = TextEditingController();
  final _bgUrlCtrl = TextEditingController();
  final _utmSourceCtrl = TextEditingController();
  final _utmMediumCtrl = TextEditingController();
  final _utmCampaignCtrl = TextEditingController();

  bool _bannerEnabled = false;
  bool _useCustomBackground = false;
  bool _trackingEnabled = true;
  bool _loading = true;
  bool _saving = false;
  HelloAssoAdhesionConfig _current = HelloAssoAdhesionConfig.defaults;

  @override
  void initState() {
    super.initState();
    HelloAssoAdhesionService.instance.configStream().listen((cfg) {
      if (!mounted) return;
      setState(() {
        _current = cfg;
        _applyConfig(cfg);
        _loading = false;
      });
    });
  }

  void _applyConfig(HelloAssoAdhesionConfig cfg) {
    _bannerEnabled = cfg.bannerEnabled;
    _useCustomBackground = cfg.useCustomBackground;
    _trackingEnabled = cfg.trackingEnabled;
    _syncCtrl(_urlCtrl, cfg.helloAssoUrl);
    _syncCtrl(_supportUrlCtrl, cfg.helloAssoSupportUrl);
    _syncCtrl(_titleCtrl, cfg.title);
    _syncCtrl(_subtitleCtrl, cfg.subtitle);
    _syncCtrl(_ctaCtrl, cfg.ctaLabel);
    _syncCtrl(_supportTitleCtrl, cfg.supportTitle);
    _syncCtrl(_supportSubtitleCtrl, cfg.supportSubtitle);
    _syncCtrl(_supportCtaCtrl, cfg.supportCtaLabel);
    _syncCtrl(_bgUrlCtrl, cfg.backgroundUrl);
    _syncCtrl(_utmSourceCtrl, cfg.utmSource);
    _syncCtrl(_utmMediumCtrl, cfg.utmMedium);
    _syncCtrl(_utmCampaignCtrl, cfg.utmCampaign);
  }

  void _syncCtrl(TextEditingController c, String v) {
    if (c.text != v) c.text = v;
  }

  HelloAssoAdhesionConfig _buildFromForm() {
    return _current.copyWith(
      bannerEnabled: _bannerEnabled,
      helloAssoUrl: _urlCtrl.text.trim(),
      helloAssoSupportUrl: _supportUrlCtrl.text.trim(),
      title: _titleCtrl.text.trim(),
      subtitle: _subtitleCtrl.text.trim(),
      ctaLabel: _ctaCtrl.text.trim(),
      supportTitle: _supportTitleCtrl.text.trim(),
      supportSubtitle: _supportSubtitleCtrl.text.trim(),
      supportCtaLabel: _supportCtaCtrl.text.trim(),
      useCustomBackground: _useCustomBackground,
      backgroundUrl: _bgUrlCtrl.text.trim(),
      trackingEnabled: _trackingEnabled,
      utmSource: _utmSourceCtrl.text.trim(),
      utmMedium: _utmMediumCtrl.text.trim(),
      utmCampaign: _utmCampaignCtrl.text.trim(),
    );
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final next = _buildFromForm();
      await HelloAssoAdhesionService.instance.saveConfig(next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Configuration adhésion enregistrée',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: adminGreenAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur : $e'),
            backgroundColor: adminRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _supportUrlCtrl.dispose();
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _ctaCtrl.dispose();
    _supportTitleCtrl.dispose();
    _supportSubtitleCtrl.dispose();
    _supportCtaCtrl.dispose();
    _bgUrlCtrl.dispose();
    _utmSourceCtrl.dispose();
    _utmMediumCtrl.dispose();
    _utmCampaignCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(color: AdminModuleColors.communaute),
        ),
      );
    }

    final preview = _buildFromForm();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: adminCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: adminBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bandeau adhésion (accueil)',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Entre le hero et « Prochain match ». Pendant la campagne : CTA adhésion. '
                'Après la fin de campagne : bandeau soutien (pas d’adhésion). '
                'Masqué pour les adhérents actifs. Désactiver pendant la review App Store.',
                style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Afficher le bandeau adhésion',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: adminTextPrimary,
                  ),
                ),
                value: _bannerEnabled,
                activeThumbColor: AdminModuleColors.communaute,
                onChanged: (v) => setState(() => _bannerEnabled = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: adminCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: adminBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Textes & lien HelloAsso',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 10),
              AdminField(ctrl: _urlCtrl, label: 'URL formulaire HelloAsso (adhésion)'),
              const SizedBox(height: 8),
              AdminField(ctrl: _titleCtrl, label: 'Titre (campagne ouverte)'),
              const SizedBox(height: 8),
              AdminField(ctrl: _subtitleCtrl, label: 'Sous-titre (campagne ouverte)'),
              const SizedBox(height: 8),
              AdminField(ctrl: _ctaCtrl, label: 'Libellé CTA (campagne ouverte)'),
              const SizedBox(height: 14),
              Text(
                'Après la campagne (soutien)',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Lien don / soutien HelloAsso (pas forcément le formulaire d’adhésion). '
                'Le bandeau affiche ces textes une fois la campagne close.',
                style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
              ),
              const SizedBox(height: 8),
              AdminField(
                ctrl: _supportUrlCtrl,
                label: 'URL HelloAsso soutien / don',
              ),
              const SizedBox(height: 8),
              AdminField(ctrl: _supportTitleCtrl, label: 'Titre (campagne close)'),
              const SizedBox(height: 8),
              AdminField(
                ctrl: _supportSubtitleCtrl,
                label: 'Sous-titre (campagne close)',
              ),
              const SizedBox(height: 8),
              AdminField(
                ctrl: _supportCtaCtrl,
                label: 'Libellé CTA (campagne close)',
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Image de fond personnalisée (Storage URL)',
                  style: GoogleFonts.inter(fontSize: 12, color: adminTextPrimary),
                ),
                value: _useCustomBackground,
                activeThumbColor: AdminModuleColors.communaute,
                onChanged: (v) => setState(() => _useCustomBackground = v),
              ),
              if (_useCustomBackground) ...[
                const SizedBox(height: 8),
                AdminField(ctrl: _bgUrlCtrl, label: 'URL image (Storage)'),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: adminCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: adminBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tracking UTM',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Ajouter les paramètres UTM à l’URL',
                  style: GoogleFonts.inter(fontSize: 12, color: adminTextPrimary),
                ),
                value: _trackingEnabled,
                activeThumbColor: AdminModuleColors.communaute,
                onChanged: (v) => setState(() => _trackingEnabled = v),
              ),
              const SizedBox(height: 8),
              AdminField(ctrl: _utmSourceCtrl, label: 'utm_source'),
              const SizedBox(height: 8),
              AdminField(ctrl: _utmMediumCtrl, label: 'utm_medium'),
              const SizedBox(height: 8),
              AdminField(ctrl: _utmCampaignCtrl, label: 'utm_campaign'),
              if (preview.buildTrackedUrl().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  'URL générée',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: adminGrey,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  preview.buildTrackedUrl(),
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: AdminModuleColors.communaute,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'APERÇU',
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: adminGrey,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          preview.isAdhesionCampaignOpen()
              ? 'Mode actuel : campagne ouverte (adhésion).'
              : 'Mode actuel : campagne close (soutien).',
          style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
        ),
        const SizedBox(height: 8),
        AdhesionBanner(preview: preview),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: AdminModuleColors.communaute,
              foregroundColor: Colors.black,
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.black,
                    ),
                  )
                : Text(
                    'Enregistrer la configuration',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w800),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Admin — écran plein écran à l’ouverture (indépendant du bandeau).
class AdhesionSplashAdminSection extends StatefulWidget {
  const AdhesionSplashAdminSection({super.key});

  @override
  State<AdhesionSplashAdminSection> createState() =>
      _AdhesionSplashAdminSectionState();
}

class _AdhesionSplashAdminSectionState extends State<AdhesionSplashAdminSection> {
  final _titleCtrl = TextEditingController();
  final _subtitleCtrl = TextEditingController();
  final _ctaCtrl = TextEditingController();
  final _imageUrlCtrl = TextEditingController();
  final _countCtrl = TextEditingController();
  final _countLabelCtrl = TextEditingController();
  final _partnerCtrl = TextEditingController();
  final _fmt = DateFormat('dd/MM/yyyy HH:mm');

  bool _splashEnabled = false;
  bool _photoOnly = false;
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  String? _error;
  HelloAssoAdhesionConfig _current = HelloAssoAdhesionConfig.defaults;

  @override
  void initState() {
    super.initState();
    HelloAssoAdhesionService.instance.configStream().listen((cfg) {
      if (!mounted) return;
      setState(() {
        _current = cfg;
        _applyConfig(cfg);
        _loading = false;
      });
    });
  }

  void _applyConfig(HelloAssoAdhesionConfig cfg) {
    _splashEnabled = cfg.splashEnabled;
    _photoOnly = cfg.splashPhotoOnly;
    _syncCtrl(_titleCtrl, cfg.splashTitle);
    _syncCtrl(_subtitleCtrl, cfg.splashSubtitle);
    _syncCtrl(_ctaCtrl, cfg.splashCtaLabel);
    _syncCtrl(_imageUrlCtrl, cfg.splashImageUrl);
    _syncCtrl(_countCtrl, cfg.memberCount.toString());
    _syncCtrl(_countLabelCtrl, cfg.memberCountLabel);
    _syncCtrl(_partnerCtrl, cfg.splashPartnerName);
  }

  void _syncCtrl(TextEditingController c, String v) {
    if (c.text != v) c.text = v;
  }

  HelloAssoAdhesionConfig _buildFromForm() {
    final count = int.tryParse(_countCtrl.text.trim()) ?? 0;
    return _current.copyWith(
      splashEnabled: _splashEnabled,
      splashPhotoOnly: _photoOnly,
      splashTitle: _titleCtrl.text.trim(),
      splashSubtitle: _subtitleCtrl.text.trim(),
      splashCtaLabel: _ctaCtrl.text.trim(),
      splashImageUrl: _imageUrlCtrl.text.trim(),
      splashPartnerName: _partnerCtrl.text.trim(),
      memberCount: count < 0 ? 0 : count,
      memberCountLabel: _countLabelCtrl.text.trim(),
    );
  }

  String _errorLabel(Object e) {
    if (e is StateError) {
      return switch (e.message) {
        'splash_too_large' => 'Fichier trop lourd (1,5 Mo max).',
        'splash_format' => 'Format refusé — PNG, JPG ou WebP.',
        'splash_empty' => 'Fichier vide — réessaie.',
        'not_authenticated' => 'Connecte-toi pour uploader.',
        _ => 'Erreur : $e',
      };
    }
    return 'Erreur : $e';
  }

  Future<void> _persist(HelloAssoAdhesionConfig next) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await HelloAssoAdhesionService.instance.saveConfig(next);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _errorLabel(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _runDays(int days) async {
    final now = DateTime.now();
    await _persist(
      _buildFromForm().copyWith(
        splashPhotoOnly: true,
        splashPartnerStartsAt: now,
        splashPartnerEndsAt: now.add(Duration(days: days)),
      ),
    );
  }

  Future<void> _pickEnd() async {
    final initial = _current.splashPartnerEndsAt?.toLocal() ??
        DateTime.now().add(const Duration(days: 15));
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 400)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted) return;
    final end = DateTime(
      day.year,
      day.month,
      day.day,
      time?.hour ?? 23,
      time?.minute ?? 59,
    );
    await _persist(
      _buildFromForm().copyWith(
        splashPhotoOnly: true,
        splashPartnerStartsAt:
            _current.splashPartnerStartsAt ?? DateTime.now(),
        splashPartnerEndsAt: end,
      ),
    );
  }

  Future<void> _upload() async {
    if (_uploading) return;
    late final PickedImageBytes picked;
    try {
      final result = await pickImageBytes(
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp'],
      );
      if (result == null) return;
      picked = result;
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _errorLabel(e));
      return;
    }
    if (picked.bytes.length > HelloAssoAdhesionConfig.splashMaxFileBytes) {
      setState(() => _error = 'Fichier trop lourd (1,5 Mo max).');
      return;
    }
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      await HelloAssoAdhesionService.instance.saveConfig(_buildFromForm());
      await HelloAssoAdhesionService.instance.uploadSplashPhoto(
        bytes: picked.bytes,
        extension: picked.extension,
        originalName: picked.name,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _errorLabel(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final next = _buildFromForm();
      await HelloAssoAdhesionService.instance.saveConfig(next);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Écran d’ouverture enregistré',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: adminGreenAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur : $e'),
            backgroundColor: adminRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _ctaCtrl.dispose();
    _imageUrlCtrl.dispose();
    _countCtrl.dispose();
    _countLabelCtrl.dispose();
    _partnerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(color: AdminModuleColors.communaute),
        ),
      );
    }

    final preview = _buildFromForm();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: adminCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: adminBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Écran d’ouverture',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Plein écran après le camion DVCR. Indépendant du bandeau. '
                'Par défaut : photo du camion + textes adhésion. '
                'Tu peux remplacer par une photo partenaire, sans rien écrire, 7 / 15 / 30 jours. '
                'Les utilisateurs ferment avec « Plus tard ». '
                'L’adhésion HelloAsso est masquée aux adhérents actifs ; la pub photo s’affiche pour tout le monde.',
                style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Afficher l’écran d’ouverture aujourd’hui',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: adminTextPrimary,
                  ),
                ),
                value: _splashEnabled,
                activeThumbColor: AdminModuleColors.communaute,
                onChanged: (v) => setState(() => _splashEnabled = v),
              ),
              if (_splashEnabled &&
                  !_photoOnly &&
                  !_current.isAdhesionCampaignOpen()) ...[
                const SizedBox(height: 6),
                Text(
                  'La campagne d’adhésion est close : l’écran d’ouverture ne s’affichera pas, même avec le switch activé.',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: adminRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (_splashEnabled &&
                  !_photoOnly &&
                  _current.helloAssoUrl.trim().isEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Renseigne l’URL HelloAsso dans la section bandeau (lien partagé).',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: adminRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: adminCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: adminBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pub photo (partenaires)',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tu n’écris rien : la photo remplace le camion et tous les textes. '
                'À la fin des 15 jours, le splash adhésion camion revient.',
                style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  AdminStatusChip(
                    label: preview.isPartnerPhotoSplashActive()
                        ? 'EN COURS'
                        : 'OFF',
                    color: preview.isPartnerPhotoSplashActive()
                        ? adminGreen
                        : adminGrey,
                  ),
                  if (_current.splashPartnerEndsAt != null) ...[
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'jusqu’au ${_fmt.format(_current.splashPartnerEndsAt!.toLocal())}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: adminGrey,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Photo seule — tu n’écris rien',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: adminTextPrimary,
                  ),
                ),
                subtitle: Text(
                  _current.hasSplashPhoto
                      ? 'Les gens voient uniquement cette photo.'
                      : 'Importe une photo d’abord.',
                  style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
                ),
                value: _photoOnly,
                activeThumbColor: AdminModuleColors.communaute,
                onChanged: _saving
                    ? null
                    : (v) {
                        setState(() => _photoOnly = v);
                        _persist(_buildFromForm().copyWith(splashPhotoOnly: v));
                      },
              ),
              AdminField(
                ctrl: _partnerCtrl,
                label: 'Partenaire (interne, pas affiché)',
                hint: 'Ex. Boulangerie Dupont',
              ),
              const SizedBox(height: 8),
              Text(
                'Durée de la pub',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AdminFilterBtn(
                    label: '7 jours',
                    selected: false,
                    onTap: _saving ? () {} : () => _runDays(7),
                  ),
                  AdminFilterBtn(
                    label: '15 jours',
                    selected: false,
                    onTap: _saving ? () {} : () => _runDays(15),
                  ),
                  AdminFilterBtn(
                    label: '30 jours',
                    selected: false,
                    onTap: _saving ? () {} : () => _runDays(30),
                  ),
                  AdminFilterBtn(
                    label: 'Date de fin…',
                    selected: false,
                    onTap: _saving ? () {} : () => _pickEnd(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Photo — portrait 1080×1920, JPG, 1,5 Mo max. '
                'Sans photo = le camion DVCR.',
                style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 180,
                  child: AspectRatio(
                    aspectRatio: 9 / 16,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: adminBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: adminBorder),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(9),
                        child: _current.hasSplashPhoto
                            ? DvcrNetworkImage(
                                _current.splashImageUrl,
                                fit: BoxFit.cover,
                                cacheWidth: 360,
                              )
                            : Center(
                                child: Text(
                                  'Camion DVCR',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: adminGrey,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  FilledButton.icon(
                    onPressed: _uploading ? null : _upload,
                    style: FilledButton.styleFrom(
                      backgroundColor: AdminModuleColors.communaute,
                      foregroundColor: Colors.black,
                    ),
                    icon: _uploading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Icon(Icons.upload_rounded, size: 18),
                    label: Text(
                      _current.hasSplashPhoto
                          ? 'Remplacer la photo'
                          : 'Importer la photo',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (_current.hasSplashPhoto) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => HelloAssoAdhesionService.instance
                              .clearSplashPhoto(),
                      child: Text(
                        'Remettre le camion',
                        style: GoogleFonts.inter(color: adminRed),
                      ),
                    ),
                  ],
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
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: adminCard,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: adminBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Contenu de l’écran (camion)',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Textes sur le camion DVCR. Invisibles pendant une pub photo partenaire.',
                style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
              ),
              const SizedBox(height: 10),
              AdminField(ctrl: _titleCtrl, label: 'Titre'),
              const SizedBox(height: 8),
              AdminField(ctrl: _subtitleCtrl, label: 'Sous-titre', maxLines: 2),
              const SizedBox(height: 8),
              AdminField(ctrl: _ctaCtrl, label: 'Libellé CTA'),
              const SizedBox(height: 8),
              AdminField(
                ctrl: _imageUrlCtrl,
                label: 'URL photo d’en-tête (Storage)',
                hint: 'Vide = image du bandeau / asset par défaut',
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: AdminField(
                      ctrl: _countCtrl,
                      label: 'Compteur (manuel)',
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: AdminField(
                      ctrl: _countLabelCtrl,
                      label: 'Libellé compteur',
                      hint: 'personnes ont rejoint',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Le compteur n’apparaît que s’il est > 0.',
                style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'APERÇU ÉCRAN',
          style: GoogleFonts.inter(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: adminGrey,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 420,
            width: double.infinity,
            child: IgnorePointer(
              child: AdhesionSplashOverlay(preview: preview),
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: AdminModuleColors.communaute,
              foregroundColor: Colors.black,
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.black,
                    ),
                  )
                : Text(
                    'Enregistrer l’écran d’ouverture',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w800),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Stats clics bandeau + paiements HelloAsso.
class AdhesionStatsAdminSection extends StatelessWidget {
  const AdhesionStatsAdminSection({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: HelloAssoAdhesionService.instance.clicksStream(limit: 1000),
      builder: (context, clickSnap) {
        final clicks = clickSnap.data?.docs ?? [];
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: HelloAssoAdhesionService.instance.donationsStream(limit: 500),
          builder: (context, donSnap) {
            final donations = donSnap.data?.docs ?? [];
            final appPaid = donations
                .where((d) =>
                    HelloAssoAdhesionService.isAppAttributedPayment(d.data()))
                .length;
            final homeClicks =
                clicks.where((c) => (c.data()['slot'] ?? '') == 'home').length;
            final splashClicks =
                clicks.where((c) => (c.data()['slot'] ?? '') == 'splash').length;

            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: adminCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: adminBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Statistiques',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: adminTextPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _StatRow(
                    label: 'Clics bandeau (accueil)',
                    value: '$homeClicks',
                  ),
                  _StatRow(
                    label: 'Clics écran d’ouverture',
                    value: '$splashClicks',
                  ),
                  _StatRow(
                    label: 'Clics total (tous emplacements)',
                    value: '${clicks.length}',
                  ),
                  _StatRow(
                    label: 'Paiements HelloAsso (total)',
                    value: '${donations.length}',
                  ),
                  _StatRow(
                    label: 'Paiements via app (metadata.source = dvcr_app)',
                    value: '$appPaid',
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Phase 2 : lier automatiquement userId au checkout HelloAsso.',
                    style: GoogleFonts.inter(fontSize: 10, color: adminGrey),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;

  const _StatRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: GoogleFonts.inter(fontSize: 12, color: adminGrey),
            ),
          ),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AdminModuleColors.communaute,
            ),
          ),
        ],
      ),
    );
  }
}

/// Instructions webhook HelloAsso (URL publique, secret côté Firebase).
class AdhesionWebhookAdminSection extends StatelessWidget {
  const AdhesionWebhookAdminSection({super.key});

  @override
  Widget build(BuildContext context) {
    final projectId = DefaultFirebaseOptions.currentPlatform.projectId;
    final webhookUrl =
        HelloAssoAdhesionService.webhookUrlForProject(projectId);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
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
              const Icon(Icons.webhook_rounded,
                  color: AdminModuleColors.communaute, size: 18),
              const SizedBox(width: 8),
              Text(
                'Webhook HelloAsso',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: adminTextPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Colle cette URL dans HelloAsso → Paramètres → Webhooks. '
            'Le secret HMAC est stocké dans Firebase Secrets (HELLOASSO_WEBHOOK_SECRET) — ne jamais l’exposer dans l’app.',
            style: GoogleFonts.inter(fontSize: 11, color: adminGrey, height: 1.4),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: adminBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: adminBorder),
            ),
            child: SelectableText(
              webhookUrl,
              style: GoogleFonts.robotoMono(
                fontSize: 11,
                color: AdminModuleColors.communaute,
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: webhookUrl));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'URL webhook copiée',
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                  backgroundColor: adminGreenAccent,
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: Text(
              'Copier l’URL',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AdminModuleColors.communaute,
              side: BorderSide(color: AdminModuleColors.communaute.withAlpha(140)),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Configuration HelloAsso',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: adminTextPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '1. Événements : Payment (authorized / processed)\n'
            '2. Signature : header x-ha-signature (HMAC SHA-256 du corps brut)\n'
            '3. Metadata formulaire : ajouter userId (UID Firebase) et source = dvcr_app pour rattacher les paiements\n'
            '4. Vérifier les paiements non rattachés dans la section ci-dessous',
            style: GoogleFonts.inter(fontSize: 11, color: adminGrey, height: 1.5),
          ),
        ],
      ),
    );
  }
}

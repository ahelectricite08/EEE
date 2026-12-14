import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../admin_controller.dart';
import '../../admin_module_shell.dart';
import '../../admin_module_colors.dart';
import '../../admin_palette.dart';
import '../../admin_form_widgets.dart';

class NotifsTab extends StatefulWidget {
  final bool embedded;

  const NotifsTab({super.key, this.embedded = false});

  @override
  State<NotifsTab> createState() => _NotifsTabState();
}

class _NotifsTabState extends State<NotifsTab> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _articleIdCtrl = TextEditingController();
  final _matchIdCtrl = TextEditingController();

  /// club | reminder | article | adherent | team
  String _intent = 'club';
  /// all | ios | android — seulement Adhérents et Équipe (envoi par téléphone).
  String _targetPlatform = 'all';
  String _adherentSeason = '';
  List<String> _targetUserIds = const [];
  bool _sendToAllNamed = true;
  /// Envoi uniquement sur les appareils du compte admin connecté (bypass maintenance).
  bool _testOnlyMyDevices = false;
  bool _sending = false;
  String? _lastQueueDocId;
  AdminController? _adminCtrl;

  static const _maxTitle = 100;
  static const _maxBody = 360;

  static const _intents = [
    ('club', 'Message club', Icons.campaign_rounded),
    ('reminder', 'Rappel match', Icons.alarm_rounded),
    ('article', 'Renvoyer une actu', Icons.newspaper_rounded),
    ('adherent', 'Adhérents', Icons.handshake_rounded),
    ('team', 'Équipe DVCR', Icons.volunteer_activism_rounded),
  ];

  bool get _platformFilter =>
      !_testOnlyMyDevices && (_intent == 'adherent' || _intent == 'team');

  @override
  void initState() {
    super.initState();
    _titleCtrl.addListener(() => setState(() {}));
    _bodyCtrl.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = AdminController.maybeOf(context);
    if (!identical(next, _adminCtrl)) {
      _adminCtrl?.removeListener(_consumePendingNotif);
      _adminCtrl = next;
      _adminCtrl?.addListener(_consumePendingNotif);
    }
    _consumePendingNotif();
  }

  @override
  void dispose() {
    _adminCtrl?.removeListener(_consumePendingNotif);
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _articleIdCtrl.dispose();
    _matchIdCtrl.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: GoogleFonts.inter(fontWeight: FontWeight.w600),
        ),
        backgroundColor: adminRed,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _consumePendingNotif() {
    final draft = _adminCtrl?.takePendingNotif();
    if (draft == null || !mounted) return;
    setState(() {
      _intent = _knownIntent(draft.intent);
      if (draft.title.isNotEmpty) _titleCtrl.text = draft.title;
      if (draft.body.isNotEmpty) _bodyCtrl.text = draft.body;
      if (draft.matchId.isNotEmpty) _matchIdCtrl.text = draft.matchId;
      if (draft.articleId.isNotEmpty) _articleIdCtrl.text = draft.articleId;
      _adherentSeason = draft.season;
      _targetUserIds = List<String>.of(draft.userIds);
      _sendToAllNamed = draft.sendToAll || draft.userIds.isEmpty;
    });
  }

  static String _knownIntent(String raw) {
    switch (raw) {
      case 'reminder':
      case 'article':
      case 'adherent':
      case 'team':
        return raw;
      default:
        return 'club';
    }
  }

  void _fillFromQueueDoc(Map<String, dynamic> d) {
    setState(() {
      _titleCtrl.text = (d['title'] ?? '').toString();
      _bodyCtrl.text = (d['body'] ?? '').toString();
      final audience = (d['targetAudience'] ?? 'all').toString();
      final action = (d['actionType'] ?? 'none').toString();
      if (audience == 'adherent') {
        _intent = 'adherent';
      } else if (audience == 'team_dvcr') {
        _intent = 'team';
      } else if (action == 'match_reminder' || action == 'match') {
        _intent = 'reminder';
      } else if (action == 'article') {
        _intent = 'article';
      } else {
        _intent = 'club';
      }
      final tp = (d['targetPlatform'] ?? 'all').toString();
      if (['all', 'ios', 'android'].contains(tp)) {
        _targetPlatform = tp;
      }
      _articleIdCtrl.text = (d['articleId'] ?? '').toString();
      _matchIdCtrl.text = (d['matchId'] ?? '').toString();
      _adherentSeason = (d['targetAdherentSeason'] ?? '').toString();
      final ids = d['targetUserIds'];
      _targetUserIds = ids is List
          ? ids.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const [];
      _sendToAllNamed = _targetUserIds.isEmpty;
      _testOnlyMyDevices = (d['testOnlyUid'] ?? '').toString().isNotEmpty;
    });
  }

  static String _topicShortLabel(String topic) {
    switch (topic) {
      case 'dvcr_live':
        return 'Live';
      case 'dvcr_articles':
        return 'Actu';
      case 'dvcr_notifications':
        return 'Message club';
      case 'dvcr_alerts':
        return 'Mi-temps / fin';
      default:
        return 'Message club';
    }
  }

  static String historyIntentLabel(Map data) {
    final audience = (data['targetAudience'] ?? '').toString();
    final action = (data['actionType'] ?? '').toString();
    if (audience == 'adherent') return 'Adhérents';
    if (audience == 'team_dvcr') return 'Équipe DVCR';
    if (action == 'match_reminder') return 'Rappel match';
    if (action == 'article') return 'Actu';
    return _topicShortLabel((data['topic'] ?? '').toString());
  }

  String _intentWho() {
    switch (_intent) {
      case 'reminder':
        return 'Les gens qui ont « Messages DVCR et rappels de match ». Ouvre ce match.';
      case 'article':
        return 'Les gens qui ont « Nouvelles actus ». L’actu part déjà toute seule à la publication.';
      case 'adherent':
        return _sendToAllNamed
            ? 'Tous les adhérents${_adherentSeason.isEmpty ? ' actifs' : ' $_adherentSeason'}.'
            : '${_targetUserIds.length} adhérent(s) choisi(s).';
      case 'team':
        return _sendToAllNamed
            ? 'Toute l’équipe DVCR.'
            : '${_targetUserIds.length} personne(s) de l’équipe.';
      default:
        return 'Les gens qui ont « Messages DVCR et rappels de match ».';
    }
  }

  ({String topic, String audience, String action}) _deliveryForIntent() {
    switch (_intent) {
      case 'reminder':
        return (
          topic: 'dvcr_notifications',
          audience: 'all',
          action: 'match_reminder',
        );
      case 'article':
        return (
          topic: 'dvcr_articles',
          audience: 'all',
          action: 'article',
        );
      case 'adherent':
        return (
          topic: 'dvcr_notifications',
          audience: 'adherent',
          action: 'none',
        );
      case 'team':
        return (
          topic: 'dvcr_notifications',
          audience: 'team_dvcr',
          action: 'none',
        );
      default:
        return (
          topic: 'dvcr_notifications',
          audience: 'all',
          action: 'none',
        );
    }
  }

  static String _actionShortLabel(String? raw) {
    switch (raw) {
      case 'article':
        return 'Article';
      case 'match':
        return 'Match';
      case 'live':
        return 'Direct';
      case 'actus':
        return 'Liste actus';
      case 'prono':
        return 'Prono';
      default:
        return 'Centre notifs';
    }
  }

  static int _statInt(Map<String, dynamic>? map, String key) {
    if (map == null) return 0;
    final v = map[key];
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }

  static Map<String, dynamic>? _asStringKeyedMap(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) {
      try {
        return Map<String, dynamic>.from(raw);
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  static ({int iosSent, int iosFailed, int androidSent, int androidFailed})
      _parsePlatformStats(Map<String, dynamic> d) {
    final nested = _asStringKeyedMap(d['platformStats']);
    var iosSent = 0;
    var iosFailed = 0;
    var androidSent = 0;
    var androidFailed = 0;
    if (nested != null) {
      final ios = _asStringKeyedMap(nested['ios']) ?? {};
      final android = _asStringKeyedMap(nested['android']) ?? {};
      iosSent = _statInt(ios, 'sent');
      iosFailed = _statInt(ios, 'failed');
      androidSent = _statInt(android, 'sent');
      androidFailed = _statInt(android, 'failed');
    }
    if (iosSent == 0) iosSent = _statInt(d, 'iosCount');
    if (androidSent == 0) androidSent = _statInt(d, 'androidCount');
    if (iosSent == 0 && androidSent == 0) {
      final count = _statInt(d, 'recipientsCount');
      final platform = (d['targetPlatform'] ?? 'all').toString();
      if (platform == 'ios') {
        return (iosSent: count, iosFailed: 0, androidSent: 0, androidFailed: 0);
      }
      if (platform == 'android') {
        return (iosSent: 0, iosFailed: 0, androidSent: count, androidFailed: 0);
      }
    }
    return (
      iosSent: iosSent,
      iosFailed: iosFailed,
      androidSent: androidSent,
      androidFailed: androidFailed,
    );
  }

  static String statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'En file';
      case 'processing':
        return 'En cours';
      case 'sent':
        return 'Envoyé';
      case 'skipped':
        return 'Ignoré';
      case 'cancelled':
        return 'Annulé';
      case 'error':
        return 'Erreur';
      default:
        return status.isEmpty ? '—' : status;
    }
  }

  static Color statusColor(String status) {
    switch (status) {
      case 'sent':
        return adminGreenAccent;
      case 'error':
        return adminRed;
      case 'skipped':
        return adminOrange;
      case 'cancelled':
        return adminGrey;
      case 'processing':
        return AdminModuleColors.preparation;
      case 'pending':
        return adminOrange;
      default:
        return adminGrey;
    }
  }

  static bool canCancelStatus(String status) =>
      status == 'pending' || status == 'processing';

  Future<void> _cancelQueueItem(String docId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: adminCard,
        title: Text(
          'Annuler la notification ?',
          style: GoogleFonts.barlowCondensed(
            fontWeight: FontWeight.w800,
            color: adminTextPrimary,
          ),
        ),
        content: Text(
          'Si l’envoi a déjà commencé, certains appareils peuvent déjà l’avoir reçue.',
          style: GoogleFonts.inter(fontSize: 13, color: adminGrey, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Garder', style: GoogleFonts.inter(color: adminGrey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Annuler l’envoi',
              style: GoogleFonts.inter(
                color: adminRed,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      final ref = FirebaseFirestore.instance
          .collection('notifications_queue')
          .doc(docId);
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists) return;
        final status = (snap.data()?['status'] ?? 'pending').toString();
        if (!canCancelStatus(status)) {
          throw StateError('Statut actuel : ${statusLabel(status)}');
        }
        tx.update(ref, {
          'status': 'cancelled',
          'cancelledAt': FieldValue.serverTimestamp(),
          'cancelledBy': FirebaseAuth.instance.currentUser?.uid,
        });
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Notification annulée',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: adminGrey,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Impossible d’annuler : $e',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: adminRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _send() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty || body.isEmpty) return;
    if (_sending) return;
    if (title.length > _maxTitle || body.length > _maxBody) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Texte trop long (titre ≤ $_maxTitle, message ≤ $_maxBody).',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: adminRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (_testOnlyMyDevices && (uid == null || uid.isEmpty)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Connecte-toi avec ton compte admin pour le test sur ton téléphone.',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: adminRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final delivery = _deliveryForIntent();
    final articleId = _articleIdCtrl.text.trim();
    final matchId = _matchIdCtrl.text.trim();
    if (_intent == 'reminder' && matchId.isEmpty) {
      _snack('Choisis le match (colle son id).');
      return;
    }
    if (_intent == 'article' && articleId.isEmpty) {
      _snack('Colle l’id de l’article.');
      return;
    }
    if (_intent == 'article') {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('articles')
            .doc(articleId)
            .get();
        if (snap.data()?['notifSent'] == true) {
          if (!mounted) return;
          final ok = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: adminCard,
              title: Text(
                'Déjà envoyée',
                style: GoogleFonts.barlowCondensed(
                  fontWeight: FontWeight.w800,
                  color: adminTextPrimary,
                ),
              ),
              content: Text(
                'Cette actu a déjà prévenu les abonnés. Renvoyer quand même ?',
                style: GoogleFonts.inter(fontSize: 13, color: adminGrey, height: 1.4),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text('Annuler', style: GoogleFonts.inter(color: adminGrey)),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(
                    'Renvoyer',
                    style: GoogleFonts.inter(
                      color: adminRed,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          );
          if (ok != true) return;
        }
      } catch (_) {}
    }
    if ((_intent == 'adherent' || _intent == 'team') &&
        !_sendToAllNamed &&
        _targetUserIds.isEmpty) {
      _snack('Personne de sélectionné.');
      return;
    }

    setState(() => _sending = true);
    try {
      final payload = <String, dynamic>{
        'title': title,
        'body': body,
        'topic': delivery.topic,
        'createdAt': FieldValue.serverTimestamp(),
        'sentAt': FieldValue.serverTimestamp(),
        'status': 'pending',
        'actionType': delivery.action,
        'articleId': articleId,
        'matchId': matchId,
        'targetPlatform': _platformFilter ? _targetPlatform : 'all',
        'targetAudience': delivery.audience,
        'source': 'admin_envoyer',
        'createdBy': uid,
      };
      if (_intent == 'adherent' && _adherentSeason.isNotEmpty) {
        payload['targetAdherentSeason'] = _adherentSeason;
      }
      if ((_intent == 'adherent' || _intent == 'team') &&
          !_sendToAllNamed &&
          _targetUserIds.isNotEmpty) {
        payload['targetUserIds'] = _targetUserIds;
      }
      if (_testOnlyMyDevices && uid != null) {
        payload['testOnlyUid'] = uid;
      }
      final docRef = await FirebaseFirestore.instance
          .collection('notifications_queue')
          .add(payload);
      if (!mounted) return;
      setState(() => _lastQueueDocId = docRef.id);
      _titleCtrl.clear();
      _bodyCtrl.clear();
      _articleIdCtrl.clear();
      _matchIdCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _testOnlyMyDevices
                ? 'Test mis en file — suivi ci-dessous.'
                : 'Notification mise en file — envoi en arrière-plan.',
            style: GoogleFonts.inter(fontWeight: FontWeight.w600),
          ),
          backgroundColor: adminGreenAccent,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Échec de mise en file : $e',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: adminRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Widget _platformStrip() {
    if (_testOnlyMyDevices) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: adminGold.withAlpha(22),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: adminGold.withAlpha(100)),
        ),
        child: Row(
          children: [
            Icon(Icons.science_rounded, size: 16, color: adminGold),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Mode test : tous tes appareils enregistrés (iPhone + Android si connectés).',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: adminGold,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: _platformSegment(
            value: 'all',
            label: 'Tous',
            subtitle: 'iOS + Android',
            icon: Icons.devices_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _platformSegment(
            value: 'ios',
            label: 'iPhone',
            subtitle: 'iOS uniquement',
            icon: Icons.phone_iphone_rounded,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _platformSegment(
            value: 'android',
            label: 'Android',
            subtitle: 'Android uniquement',
            icon: Icons.android_rounded,
          ),
        ),
      ],
    );
  }

  Widget _platformSegment({
    required String value,
    required String label,
    required String subtitle,
    required IconData icon,
  }) {
    final sel = _targetPlatform == value;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _targetPlatform = value),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            color: sel ? AdminModuleColors.preparation.withAlpha(24) : adminSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: sel ? AdminModuleColors.preparation.withAlpha(180) : adminBorder,
              width: sel ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 22, color: sel ? AdminModuleColors.preparation : adminGrey),
              const SizedBox(height: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: sel ? adminTextPrimary : adminGrey,
                ),
              ),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 9,
                  fontWeight: FontWeight.w500,
                  color: sel ? AdminModuleColors.preparation.withAlpha(200) : adminGrey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _channelStrip() {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final intent in _intents)
          _channelSegment(
            topicValue: intent.$1,
            label: intent.$2,
            icon: intent.$3,
          ),
      ],
    );
  }

  Widget _channelSegment({
    required String topicValue,
    required String label,
    required IconData icon,
  }) {
    final sel = _intent == topicValue;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => setState(() => _intent = topicValue),
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: sel ? adminCard : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: sel ? AdminModuleColors.preparation.withAlpha(200) : Colors.transparent,
              width: sel ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: sel ? AdminModuleColors.preparation : adminGrey),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.inter(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: sel ? adminTextPrimary : adminGrey,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _previewCard() {
    final title = _titleCtrl.text.trim().isEmpty
        ? 'Titre de la notification'
        : _titleCtrl.text.trim();
    final bodyLines = _bodyCtrl.text.trim().isEmpty
        ? 'Message affiché sous le titre sur l’appareil.'
        : _bodyCtrl.text.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: adminSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: adminBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.visibility_rounded, size: 16, color: adminGrey),
              const SizedBox(width: 8),
              Text(
                'APERÇU',
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: adminGrey,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              if (_platformFilter)
                _PlatformTargetBadge(platform: _targetPlatform),
              const SizedBox(width: 6),
              Text(
                _intents
                    .firstWhere(
                      (e) => e.$1 == _intent,
                      orElse: () => _intents.first,
                    )
                    .$2,
                style: GoogleFonts.inter(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: AdminModuleColors.preparation,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: adminCard,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(10),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: adminGold.withAlpha(35),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.sports_soccer_rounded,
                    color: adminGold,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DVCR',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: adminGrey,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: adminTextPrimary,
                          height: 1.2,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bodyLines,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: adminGrey,
                          height: 1.3,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sendButton() {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: _sending ? null : _send,
        icon: _sending
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: adminOnAccent,
                ),
              )
            : const Icon(Icons.send_rounded, size: 18),
        label: Text(
          _sending ? 'MISE EN FILE…' : 'ENVOYER LA NOTIFICATION',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: AdminModuleColors.preparation,
          foregroundColor: adminOnAccent,
          disabledBackgroundColor: AdminModuleColors.preparation.withAlpha(80),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget _lastSendResultPanel() {
    final docId = _lastQueueDocId;
    if (docId == null) return const SizedBox.shrink();

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('notifications_queue')
          .doc(docId)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData || !snap.data!.exists) {
          return const SizedBox.shrink();
        }
        final d = snap.data!.data() as Map<String, dynamic>? ?? {};
        final status = (d['status'] ?? 'pending').toString();
        if (status == 'pending' || status == 'processing') {
          final inFlight = status == 'processing';
          return AdminModuleSection(
            eyebrow: 'Suivi',
            title: inFlight ? 'Envoi en cours…' : 'En file d’attente…',
            subtitle: inFlight
                ? 'La Cloud Function distribue les push (iOS / Android).'
                : 'En attente du worker — tu peux encore annuler.',
            accent: AdminModuleColors.preparation,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AdminModuleColors.preparation,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        inFlight
                            ? 'Distribution FCM en arrière-plan…'
                            : 'Mise en file réussie — démarrage imminent.',
                        style: GoogleFonts.inter(fontSize: 12, color: adminGrey),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _cancelQueueItem(docId),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: Text(
                      'Annuler',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w700),
                    ),
                    style: TextButton.styleFrom(foregroundColor: adminRed),
                  ),
                ),
              ],
            ),
          );
        }

        return AdminModuleSection(
          eyebrow: 'Résultat',
          title: status == 'sent'
              ? 'Notification envoyée'
              : status == 'skipped'
                  ? 'Envoi ignoré'
                  : status == 'cancelled'
                      ? 'Notification annulée'
                      : 'Échec d’envoi',
          subtitle: (d['title'] ?? '').toString(),
          accent: statusColor(status),
          child: _DeliveryResultBody(data: d),
        );
      },
    );
  }

  Widget _historyList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('notifications_queue')
          .orderBy('sentAt', descending: true)
          .limit(30)
          .snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Erreur historique : ${snap.error}',
              style: GoogleFonts.inter(color: adminRed, fontSize: 13),
            ),
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(color: AdminModuleColors.preparation),
            ),
          );
        }
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
            decoration: BoxDecoration(
              color: adminSurface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: adminBorder),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.outbox_rounded,
                  size: 40,
                  color: adminGrey.withAlpha(160),
                ),
                const SizedBox(height: 12),
                Text(
                  'Aucune notification envoyée',
                  style: GoogleFonts.barlowCondensed(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: adminTextPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'L’historique affiche le statut et le détail iOS / Android.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: adminGrey,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          );
        }
        return Column(
          children: docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return _HistoryTile(
              data: data,
              onReload: () => _fillFromQueueDoc(data),
              onCancel: canCancelStatus((data['status'] ?? '').toString())
                  ? () => _cancelQueueItem(doc.id)
                  : null,
              onCopy: () async {
                final text = '${data['title'] ?? ''}\n${data['body'] ?? ''}';
                await Clipboard.setData(ClipboardData(text: text));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Copié',
                        style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                      ),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
            );
          }).toList(),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final titleLen = _titleCtrl.text.length;
    final bodyLen = _bodyCtrl.text.length;
    final titleOk = titleLen <= _maxTitle;
    final bodyOk = bodyLen <= _maxBody;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, widget.embedded ? 8 : 12, 16, 28),
      children: [
        if (!widget.embedded) ...[
          AdminModuleHeader(
            title: 'Notifications',
            subtitle:
                'Un envoi : message club, rappel, actu, adhérents ou équipe.',
            icon: Icons.notifications_active_rounded,
            accent: AdminModuleColors.preparation,
          ),
          const SizedBox(height: 16),
        ],

        AdminModuleSection(
          eyebrow: 'Composer',
          title: 'Nouvelle notification',
          subtitle: _testOnlyMyDevices
              ? 'Test sur ton compte — exempté de la maintenance push.'
              : 'Choisis qui reçoit, rédige, envoie. L’historique est en dessous.',
          accent: AdminModuleColors.preparation,
          wrapInCard: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: adminCardDecoration(
                  radius: 16,
                  borderColor: AdminModuleColors.preparation.withAlpha(55),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'QUI REÇOIT',
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: adminGrey,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _channelStrip(),
                    const SizedBox(height: 8),
                    Text(
                      _intentWho(),
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: adminGrey,
                        height: 1.35,
                      ),
                    ),
                    if (_platformFilter) ...[
                      const SizedBox(height: 16),
                      Text(
                        'TÉLÉPHONE',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: adminGrey,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _platformStrip(),
                    ],
                    const SizedBox(height: 10),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _testOnlyMyDevices,
                      onChanged: (v) => setState(() => _testOnlyMyDevices = v),
                      activeTrackColor: adminGold.withAlpha(140),
                      title: Text(
                        'Test sur mon compte uniquement',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: adminTextPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Envoie sur ton iPhone/Android connectés — exempté de la maintenance.',
                        style: GoogleFonts.inter(
                          fontSize: 10,
                          color: adminGrey,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: adminSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: adminBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AdminField(
                      ctrl: _titleCtrl,
                      label: 'Titre',
                      hint: 'Titre de la notification',
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '$titleLen / $_maxTitle',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: titleOk ? adminGrey : adminRed,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    AdminField(
                      ctrl: _bodyCtrl,
                      label: 'Message',
                      maxLines: 4,
                      hint: 'Corps du message',
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '$bodyLen / $_maxBody',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: bodyOk ? adminGrey : adminRed,
                          ),
                        ),
                      ),
                    ),
                    if (_intent == 'article') ...[
                      const SizedBox(height: 8),
                      AdminField(
                        ctrl: _articleIdCtrl,
                        label: 'Id de l’article',
                        hint: 'Document Firestore articles/…',
                      ),
                    ],
                    if (_intent == 'reminder') ...[
                      const SizedBox(height: 8),
                      AdminField(
                        ctrl: _matchIdCtrl,
                        label: 'Id du match',
                        hint: 'Prérempli depuis le menu du match',
                      ),
                    ],
                    const SizedBox(height: 14),
                    _previewCard(),
                    const SizedBox(height: 16),
                    _sendButton(),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (_lastQueueDocId != null) ...[
          const SizedBox(height: 20),
          _lastSendResultPanel(),
        ],

        const SizedBox(height: 22),
        AdminModuleSection(
          eyebrow: 'Historique',
          title: 'Derniers envois',
          subtitle:
              'File / en cours / envoyé / annulé — annule un pending via l’icône rouge.',
          accent: adminGrey,
          wrapInCard: false,
          child: _historyList(),
        ),
      ],
    );
  }
}

class _PlatformTargetBadge extends StatelessWidget {
  final String platform;

  const _PlatformTargetBadge({required this.platform});

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = switch (platform) {
      'ios' => ('iOS', Icons.phone_iphone_rounded, const Color(0xFF007AFF)),
      'android' => ('Android', Icons.android_rounded, adminGreenAccent),
      _ => ('Tous', Icons.devices_rounded, AdminModuleColors.preparation),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(100)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlatformStatChip extends StatelessWidget {
  final String platform;
  final int sent;
  final int failed;

  const _PlatformStatChip({
    required this.platform,
    required this.sent,
    required this.failed,
  });

  @override
  Widget build(BuildContext context) {
    final isIos = platform == 'ios';
    final label = isIos ? 'iPhone' : 'Android';
    final icon = isIos ? Icons.phone_iphone_rounded : Icons.android_rounded;
    final color = isIos ? const Color(0xFF007AFF) : adminGreenAccent;
    final hasSent = sent > 0;
    final hasFailed = failed > 0;

    if (!hasSent && !hasFailed) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: adminSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: adminBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: adminGrey),
            const SizedBox(width: 6),
            Text(
              '$label : 0',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: adminGrey,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withAlpha(hasSent ? 22 : 12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withAlpha(hasSent ? 120 : 60)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasSent ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 14,
            color: hasSent ? color : adminOrange,
          ),
          const SizedBox(width: 6),
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            hasFailed
                ? '$label : $sent envoyé${sent > 1 ? 's' : ''} · $failed échec${failed > 1 ? 's' : ''}'
                : '$label : $sent envoyé${sent > 1 ? 's' : ''}',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: adminTextPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryResultBody extends StatelessWidget {
  final Map<String, dynamic> data;

  const _DeliveryResultBody({required this.data});

  @override
  Widget build(BuildContext context) {
    final status = (data['status'] ?? '').toString();
    final stats = _NotifsTabState._parsePlatformStats(data);
    final targetPlatform = (data['targetPlatform'] ?? 'all').toString();
    final skipReason = (data['skipReason'] ?? '').toString();
    final err = (data['error'] ?? '').toString();
    final showIos = targetPlatform == 'all' || targetPlatform == 'ios';
    final showAndroid = targetPlatform == 'all' || targetPlatform == 'android';
    final sendMode = (data['sendMode'] ?? '').toString();
    final isTopicFanout = sendMode.startsWith('topic_');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (status == 'sent') ...[
          if (!isTopicFanout)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (showIos)
                  _PlatformStatChip(
                    platform: 'ios',
                    sent: stats.iosSent,
                    failed: stats.iosFailed,
                  ),
                if (showAndroid)
                  _PlatformStatChip(
                    platform: 'android',
                    sent: stats.androidSent,
                    failed: stats.androidFailed,
                  ),
              ],
            ),
          if (!isTopicFanout) const SizedBox(height: 10),
          Text(
            _deliverySummary(stats, targetPlatform, sendMode: sendMode),
            style: GoogleFonts.inter(
              fontSize: 12,
              color: adminGrey,
              height: 1.4,
            ),
          ),
        ] else if (status == 'skipped') ...[
          Text(
            skipReason == 'maintenance'
                ? 'Bloqué : mode maintenance actif (utilise le test sur ton compte ou désactive la maintenance).'
                : 'Aucun appareil trouvé pour cette cible — vérifie les tokens FCM enregistrés.',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: adminOrange,
              height: 1.4,
            ),
          ),
          if (data['platformStats'] != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (showIos)
                  _PlatformStatChip(
                    platform: 'ios',
                    sent: stats.iosSent,
                    failed: stats.iosFailed,
                  ),
                if (showAndroid)
                  _PlatformStatChip(
                    platform: 'android',
                    sent: stats.androidSent,
                    failed: stats.androidFailed,
                  ),
              ],
            ),
          ],
        ] else if (status == 'cancelled') ...[
          Text(
            (data['cancelNote'] ?? 'Envoi annulé.').toString(),
            style: GoogleFonts.inter(
              fontSize: 12,
              color: adminGrey,
              height: 1.4,
            ),
          ),
          if (data['platformStats'] != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (showIos)
                  _PlatformStatChip(
                    platform: 'ios',
                    sent: stats.iosSent,
                    failed: stats.iosFailed,
                  ),
                if (showAndroid)
                  _PlatformStatChip(
                    platform: 'android',
                    sent: stats.androidSent,
                    failed: stats.androidFailed,
                  ),
              ],
            ),
          ],
        ] else if (err.isNotEmpty) ...[
          Text(
            err,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: adminRed,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }

  String _deliverySummary(
    ({int iosSent, int iosFailed, int androidSent, int androidFailed}) stats,
    String targetPlatform, {
    String sendMode = '',
  }) {
    if (sendMode.startsWith('topic_')) {
      return 'Envoyé via topic FCM à tous les abonnés club (iPhone et Android). '
          'FCM ne renvoie pas un vrai compteur par OS — un 0 ici ne veut pas dire non livré.';
    }
    if (sendMode == 'test_only') {
      final iosOk = stats.iosSent > 0;
      final androidOk = stats.androidSent > 0;
      if (iosOk && androidOk) {
        return 'Test OK — iPhone (${stats.iosSent}) et Android (${stats.androidSent}).';
      }
      if (iosOk) {
        return 'Test reçu sur iPhone (${stats.iosSent}). '
            'Aucun token Android enregistré sur ce compte — ouvre l’app DVCR '
            'sur un Android connecté au même compte (notif autorisée).';
      }
      if (androidOk) {
        return 'Test reçu sur Android (${stats.androidSent}). Aucun iPhone enregistré.';
      }
      return 'Aucun token FCM sur ce compte — ouvre l’app sur le téléphone cible.';
    }
    final iosOk = stats.iosSent > 0;
    final androidOk = stats.androidSent > 0;
    if (targetPlatform == 'ios') {
      return iosOk
          ? 'Envoyé sur ${stats.iosSent} appareil${stats.iosSent > 1 ? 's' : ''} iPhone.'
          : 'Aucun iPhone n’a reçu la notification.';
    }
    if (targetPlatform == 'android') {
      return androidOk
          ? 'Envoyé sur ${stats.androidSent} appareil${stats.androidSent > 1 ? 's' : ''} Android.'
          : 'Aucun appareil Android n’a reçu la notification.';
    }
    if (iosOk && androidOk) {
      return 'Reçu sur iPhone et Android — ${stats.iosSent + stats.androidSent} appareil${stats.iosSent + stats.androidSent > 1 ? 's' : ''} au total.';
    }
    if (iosOk) {
      return 'Reçu uniquement sur iPhone (${stats.iosSent} appareil${stats.iosSent > 1 ? 's' : ''}). Aucun Android.';
    }
    if (androidOk) {
      return 'Reçu uniquement sur Android (${stats.androidSent} appareil${stats.androidSent > 1 ? 's' : ''}). Aucun iPhone.';
    }
    return 'Aucun appareil n’a confirmé la réception.';
  }
}

class _HistoryTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onReload;
  final VoidCallback onCopy;
  final VoidCallback? onCancel;

  const _HistoryTile({
    required this.data,
    required this.onReload,
    required this.onCopy,
    this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final status = (data['status'] ?? 'pending').toString();
    final skipReason = (data['skipReason'] ?? '').toString();
    final statusColor = _NotifsTabState.statusColor(status);
    final ts = data['sentAt'] ?? data['skippedAt'] ?? data['cancelledAt'] ?? data['createdAt'];
    String timeStr = '';
    if (ts is Timestamp) {
      final dt = ts.toDate().toLocal();
      timeStr =
          '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year} '
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    final err = (data['error'] ?? '').toString();
    final targetPlatform = (data['targetPlatform'] ?? 'all').toString();
    final stats = _NotifsTabState._parsePlatformStats(data);
    final showIos = targetPlatform == 'all' || targetPlatform == 'ios';
    final showAndroid = targetPlatform == 'all' || targetPlatform == 'android';
    final sendMode = (data['sendMode'] ?? '').toString();
    final isTopicFanout = sendMode.startsWith('topic_');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: adminCardDecoration(radius: 14),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onReload,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 4,
                  height: 56,
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        data['title'] ?? '',
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: adminTextPrimary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data['body'] ?? '',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: adminGrey,
                          height: 1.3,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (err.isNotEmpty && status == 'error') ...[
                        const SizedBox(height: 6),
                        Text(
                          err,
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: adminRed,
                            height: 1.25,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (status == 'skipped' && skipReason.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          skipReason == 'maintenance'
                              ? 'Bloqué : mode maintenance.'
                              : 'Bloqué : aucun appareil trouvé.',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: adminOrange,
                            height: 1.25,
                          ),
                        ),
                      ],
                      if (status == 'cancelled') ...[
                        const SizedBox(height: 6),
                        Text(
                          (data['cancelNote'] ?? 'Annulé par un admin.').toString(),
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color: adminGrey,
                            height: 1.25,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          AdminStatusChip(
                            label: _NotifsTabState.historyIntentLabel(data),
                            color: AdminModuleColors.preparation,
                          ),
                          AdminStatusChip(
                            label: _NotifsTabState._actionShortLabel(
                              data['actionType']?.toString(),
                            ),
                            color: adminGrey,
                          ),
                          _PlatformTargetBadge(platform: targetPlatform),
                          if (isTopicFanout)
                            AdminStatusChip(
                              label: 'Topic club',
                              color: adminGreenAccent,
                            ),
                        ],
                      ),
                      if (!isTopicFanout &&
                          (status == 'sent' || data['platformStats'] != null)) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (showIos)
                              _PlatformStatChip(
                                platform: 'ios',
                                sent: stats.iosSent,
                                failed: stats.iosFailed,
                              ),
                            if (showAndroid)
                              _PlatformStatChip(
                                platform: 'android',
                                sent: stats.androidSent,
                                failed: stats.androidFailed,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                Column(
                  children: [
                    IconButton(
                      tooltip: 'Recharger le formulaire',
                      onPressed: onReload,
                      icon: const Icon(
                        Icons.edit_note_rounded,
                        color: adminGrey,
                        size: 22,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Copier le texte',
                      onPressed: onCopy,
                      icon: const Icon(
                        Icons.copy_rounded,
                        color: adminGrey,
                        size: 20,
                      ),
                    ),
                    if (onCancel != null)
                      IconButton(
                        tooltip: 'Annuler l’envoi',
                        onPressed: onCancel,
                        icon: const Icon(
                          Icons.cancel_outlined,
                          color: adminRed,
                          size: 20,
                        ),
                      ),
                    AdminStatusChip(
                      label: _NotifsTabState.statusLabel(status),
                      color: statusColor,
                    ),
                    if (timeStr.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        timeStr,
                        style: GoogleFonts.inter(
                          fontSize: 9,
                          color: adminGrey,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../models/user_role.dart';
import '../../../../services/team_dvcr_members_service.dart';
import '../../../../services/user_service.dart';
import '../../admin_actions.dart';
import '../../admin_controller.dart';
import '../../admin_member_query.dart';
import '../../admin_module_colors.dart';
import '../../admin_palette.dart';

/// Liste des bénévoles (rôle `team_dvcr`) + ajout par recherche dans l’app.
class BenevoleMembersSection extends StatefulWidget {
  const BenevoleMembersSection({super.key});

  @override
  State<BenevoleMembersSection> createState() => _BenevoleMembersSectionState();
}

class _BenevoleMembersSectionState extends State<BenevoleMembersSection> {
  bool _canGrant = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadGrantAccess();
    });
  }

  Future<void> _loadGrantAccess() async {
    final ctrl = AdminController.maybeOf(context);
    if (ctrl != null) {
      // Écriture `roles` côté Firestore = isAdmin() uniquement.
      if (!mounted) return;
      setState(() {
        _canGrant = ctrl.canAction(AdminAction.assignStaffRoles);
      });
      return;
    }
    final data = await UserService.getUserData();
    final roles = UserService.parseRolesFromData(data);
    if (!mounted) return;
    setState(() => _canGrant = roles.contains(UserRole.admin));
  }

  Future<void> _openAddSheet() async {
    final granted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: adminCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => const _AddBenevoleSheet(),
    );
    if (granted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Bénévole ajouté', style: GoogleFonts.inter()),
          backgroundColor: adminGreen.withAlpha(230),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
            'Tous les comptes avec le rôle Team DVCR / bénévole, '
            'avec e-mail. Ajoute quelqu’un déjà inscrit dans l’app.',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: adminGrey,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          if (_canGrant)
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _openAddSheet,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 16),
                label: const Text('Ajouter un bénévole'),
                style: FilledButton.styleFrom(
                  backgroundColor: AdminModuleColors.communaute,
                  foregroundColor: adminSurface,
                ),
              ),
            )
          else
            Text(
              'L’attribution du rôle bénévole est réservée au poste Admin.',
              style: GoogleFonts.inter(fontSize: 11, color: adminGrey),
            ),
          const SizedBox(height: 12),
          StreamBuilder<List<TeamDvcrMember>>(
            stream: TeamDvcrMembersService.instance.watchMembers(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: adminGold,
                      strokeWidth: 2,
                    ),
                  ),
                );
              }
              final members = snap.data ?? const <TeamDvcrMember>[];
              if (members.isEmpty) {
                return Text(
                  'Aucun bénévole pour l’instant.',
                  style: GoogleFonts.inter(fontSize: 12, color: adminGrey),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${members.length} bénévole${members.length > 1 ? 's' : ''}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: adminGrey,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: adminCard,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: adminBorder),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: members.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        color: adminBorder.withAlpha(120),
                      ),
                      itemBuilder: (context, i) {
                        final m = members[i];
                        return ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor:
                                AdminModuleColors.communaute.withAlpha(36),
                            child: Icon(
                              Icons.volunteer_activism_rounded,
                              size: 16,
                              color: AdminModuleColors.communaute,
                            ),
                          ),
                          title: Text(
                            m.label,
                            style: GoogleFonts.inter(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: adminTextPrimary,
                            ),
                          ),
                          subtitle: Text(
                            m.email.isEmpty ? 'E-mail non renseigné' : m.email,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: adminGrey,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AddBenevoleSheet extends StatefulWidget {
  const _AddBenevoleSheet();

  @override
  State<_AddBenevoleSheet> createState() => _AddBenevoleSheetState();
}

class _AddBenevoleSheetState extends State<_AddBenevoleSheet> {
  final _searchCtrl = TextEditingController();
  final _users = FirebaseFirestore.instance.collection('users');
  bool _searching = false;
  bool _granting = false;
  String? _error;
  List<_Candidate> _hits = const [];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) {
      setState(() {
        _hits = const [];
        _error = 'Saisis au moins 2 caractères (nom, e-mail ou uid).';
      });
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
      _hits = const [];
    });
    try {
      final hits = await _findCandidates(q);
      if (!mounted) return;
      setState(() {
        _hits = hits;
        if (hits.isEmpty) {
          _error = 'Aucune personne trouvée dans l’app.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Recherche : $e');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<List<_Candidate>> _findCandidates(String raw) async {
    final q = raw.trim();
    final qLower = q.toLowerCase();
    final byId = <String, _Candidate>{};

    void addDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
      final data = doc.data();
      if (data == null) return;
      byId[doc.id] = _Candidate(
        uid: doc.id,
        label: adminMemberDisplayName(data, fallback: doc.id),
        email: (data['email'] ?? data['emailLower'] ?? '').toString().trim(),
        alreadyBenevole: TeamDvcrMembersService.isTeamDvcrMember(data),
        data: data,
      );
    }

    // UID exact
    if (q.length >= 20 && !q.contains('@') && !q.contains(' ')) {
      final doc = await _users.doc(q).get();
      if (doc.exists) addDoc(doc);
    }

    // E-mail exact
    if (q.contains('@')) {
      final emailSnap = await _users.where('email', isEqualTo: q).limit(5).get();
      for (final d in emailSnap.docs) {
        addDoc(d);
      }
      final lowerSnap =
          await _users.where('emailLower', isEqualTo: qLower).limit(5).get();
      for (final d in lowerSnap.docs) {
        addDoc(d);
      }
    }

    // Préfixe displayNameLower
    try {
      final nameSnap = await _users
          .where('displayNameLower', isGreaterThanOrEqualTo: qLower)
          .where('displayNameLower', isLessThan: '$qLower\uf8ff')
          .limit(20)
          .get();
      for (final d in nameSnap.docs) {
        addDoc(d);
      }
    } catch (_) {
      // Index / champ manquant : repli client ci-dessous.
    }

    // Repli : échantillon récent filtré (comme la recherche admin globale).
    if (byId.length < 8) {
      final sample = await _users
          .orderBy('createdAt', descending: true)
          .limit(200)
          .get();
      for (final d in sample.docs) {
        if (!adminMemberMatchesQuery(d.data(), qLower, extra: [d.id])) {
          continue;
        }
        addDoc(d);
        if (byId.length >= 20) break;
      }
    }

    final list = byId.values.toList()
      ..sort((a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()));
    return list;
  }

  Future<void> _grantRole(_Candidate c) async {
    if (c.alreadyBenevole || _granting) return;
    setState(() {
      _granting = true;
      _error = null;
    });
    try {
      final roles = UserService.parseRolesFromData(c.data);
      final next = <UserRole>{
        for (final r in roles)
          if (r != UserRole.supporter && !isDeprecatedMemberRole(r)) r,
        UserRole.teamDvcr,
      };
      await UserService.setUserRoles(c.uid, next);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _granting = false;
        _error = 'Attribution refusée (admin requis) : $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.person_add_alt_1_rounded,
                color: AdminModuleColors.communaute,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Ajouter un bénévole',
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: adminTextPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded, color: adminGrey),
              ),
            ],
          ),
          Text(
            'Retrouve une personne déjà inscrite (nom, e-mail ou uid), '
            'puis attribue le rôle Team DVCR.',
            style: GoogleFonts.inter(fontSize: 12, color: adminGrey, height: 1.35),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  onSubmitted: (_) => _runSearch(),
                  style: GoogleFonts.inter(fontSize: 13, color: adminTextPrimary),
                  decoration: InputDecoration(
                    hintText: 'Nom, e-mail ou uid…',
                    hintStyle: GoogleFonts.inter(fontSize: 12, color: adminGrey),
                    filled: true,
                    fillColor: adminSurface,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: adminBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: adminBorder),
                    ),
                    prefixIcon:
                        const Icon(Icons.search, size: 18, color: adminGrey),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: _searching || _granting ? null : _runSearch,
                style: FilledButton.styleFrom(
                  backgroundColor: AdminModuleColors.communaute,
                  foregroundColor: adminSurface,
                ),
                child: _searching
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Chercher'),
              ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: GoogleFonts.inter(fontSize: 12, color: adminRed),
            ),
          ],
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: _hits.isEmpty
                ? const SizedBox.shrink()
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: _hits.length,
                    separatorBuilder: (_, __) => Divider(
                      height: 1,
                      color: adminBorder.withAlpha(120),
                    ),
                    itemBuilder: (context, i) {
                      final c = _hits[i];
                      return ListTile(
                        dense: true,
                        title: Text(
                          c.label,
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: adminTextPrimary,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (c.email.isNotEmpty) c.email,
                            if (c.alreadyBenevole) 'Déjà bénévole',
                          ].join(' · '),
                          style:
                              GoogleFonts.inter(fontSize: 11, color: adminGrey),
                        ),
                        trailing: c.alreadyBenevole
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: adminGreen.withAlpha(200),
                                size: 20,
                              )
                            : TextButton(
                                onPressed:
                                    _granting ? null : () => _grantRole(c),
                                child: Text(
                                  'Ajouter',
                                  style: GoogleFonts.inter(
                                    fontWeight: FontWeight.w800,
                                    color: AdminModuleColors.communaute,
                                  ),
                                ),
                              ),
                      );
                    },
                  ),
          ),
          if (_granting)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Center(
                child: CircularProgressIndicator(
                  color: adminGold,
                  strokeWidth: 2,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Candidate {
  const _Candidate({
    required this.uid,
    required this.label,
    required this.email,
    required this.alreadyBenevole,
    required this.data,
  });

  final String uid;
  final String label;
  final String email;
  final bool alreadyBenevole;
  final Map<String, dynamic> data;
}

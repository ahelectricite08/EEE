import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_canvas.dart';
import 'auth_palette.dart';
import 'auth_text_field.dart';

/// Champs d’inscription (e-mail Firebase) + parrainage optionnel.
class AuthRegisterFormBody extends StatelessWidget {
  const AuthRegisterFormBody({
    super.key,
    required this.formKey,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.password,
    required this.confirm,
    required this.referral,
    required this.showPassword,
    required this.showConfirm,
    required this.loading,
    required this.error,
    required this.onTogglePassword,
    required this.onToggleConfirm,
    required this.onSubmit,
    required this.onGoLogin,
    this.onBrowseAsGuest,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController firstName;
  final TextEditingController lastName;
  final TextEditingController email;
  final TextEditingController password;
  final TextEditingController confirm;
  final TextEditingController referral;
  final bool showPassword;
  final bool showConfirm;
  final bool loading;
  final String? error;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirm;
  final VoidCallback onSubmit;
  final VoidCallback onGoLogin;
  final VoidCallback? onBrowseAsGuest;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
                    children: [
                      Expanded(
                        child: AuthTextField(
                          controller: firstName,
                          label: 'Prénom',
                          textCapitalization: TextCapitalization.words,
                          validator: (v) =>
                              (v?.trim().isEmpty ?? true) ? 'Requis' : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AuthTextField(
                          controller: lastName,
                          label: 'Nom',
                          textCapitalization: TextCapitalization.words,
                          validator: (v) =>
                              (v?.trim().isEmpty ?? true) ? 'Requis' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AuthTextField(
                    controller: email,
                    label: 'Adresse e-mail',
                    keyboardType: TextInputType.emailAddress,
                    validator: (v) {
                      if (v?.trim().isEmpty ?? true) return 'Requis';
                      if (!v!.contains('@')) return 'Adresse e-mail invalide';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  AuthTextField(
                    controller: password,
                    label: 'Mot de passe',
                    obscure: !showPassword,
                    suffixIcon: IconButton(
                      icon: Icon(
                        showPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: AuthPalette.muted,
                        size: 20,
                      ),
                      onPressed: onTogglePassword,
                    ),
                    validator: (v) => (v?.length ?? 0) < 6
                        ? '6 caractères minimum'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  AuthTextField(
                    controller: confirm,
                    label: 'Confirmer le mot de passe',
                    obscure: !showConfirm,
                    suffixIcon: IconButton(
                      icon: Icon(
                        showConfirm
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: AuthPalette.muted,
                        size: 20,
                      ),
                      onPressed: onToggleConfirm,
                    ),
                    validator: (v) => v != password.text
                        ? 'Les mots de passe ne correspondent pas'
                        : null,
                  ),
          _ReferralDisclosure(controller: referral),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                error!,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AuthPalette.red,
                ),
              ),
            ),
          const SizedBox(height: 16),
          AuthPrimaryButton(
            label: 'CRÉER MON COMPTE',
            loading: loading,
            onPressed: onSubmit,
          ),
          const SizedBox(height: 8),
          AuthInlineLink(
            prefix: 'Déjà un compte ? ',
            action: 'Se connecter',
            onTap: loading ? null : onGoLogin,
          ),
          if (onBrowseAsGuest != null)
            Center(
              child: TextButton(
                onPressed: loading ? null : onBrowseAsGuest,
                child: Text(
                  'Continuer sans compte',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AuthPalette.muted,
                    decoration: TextDecoration.underline,
                    decorationColor: AuthPalette.muted.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReferralDisclosure extends StatefulWidget {
  const _ReferralDisclosure({required this.controller});

  final TextEditingController controller;

  @override
  State<_ReferralDisclosure> createState() => _ReferralDisclosureState();
}

class _ReferralDisclosureState extends State<_ReferralDisclosure> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _open = widget.controller.text.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _open = !_open),
            style: TextButton.styleFrom(
              foregroundColor: AuthPalette.green,
              padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              _open ? 'Masquer le code' : 'Code de parrainage',
              style: GoogleFonts.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        if (_open) ...[
          AuthTextField(
            controller: widget.controller,
            label: 'Code (optionnel)',
            textCapitalization: TextCapitalization.characters,
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

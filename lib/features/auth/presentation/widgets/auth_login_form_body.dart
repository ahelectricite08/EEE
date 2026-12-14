import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'auth_canvas.dart';
import 'auth_palette.dart';
import 'auth_text_field.dart';

/// Champs de connexion e-mail (Firebase), sans la toile.
class AuthLoginFormBody extends StatelessWidget {
  const AuthLoginFormBody({
    super.key,
    required this.formKey,
    required this.email,
    required this.password,
    required this.showPassword,
    required this.loading,
    required this.error,
    required this.resetSent,
    required this.onTogglePassword,
    required this.onSubmit,
    required this.onResetPassword,
    required this.onGoRegister,
    this.onBrowseAsGuest,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController email;
  final TextEditingController password;
  final bool showPassword;
  final bool loading;
  final String? error;
  final bool resetSent;
  final VoidCallback onTogglePassword;
  final VoidCallback onSubmit;
  final VoidCallback onResetPassword;
  final VoidCallback onGoRegister;
  final VoidCallback? onBrowseAsGuest;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: loading ? null : onResetPassword,
                      child: Text(
                        resetSent
                            ? 'Lien envoyé — regarde tes mails'
                            : 'Mot de passe oublié ?',
                        style: GoogleFonts.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: resetSent ? AuthPalette.gold : AuthPalette.green,
                        ),
                      ),
                    ),
                  ),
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
            label: 'SE CONNECTER',
            loading: loading,
            onPressed: onSubmit,
          ),
          const SizedBox(height: 8),
          AuthInlineLink(
            prefix: 'Pas encore de compte ? ',
            action: 'S’inscrire',
            onTap: loading ? null : onGoRegister,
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

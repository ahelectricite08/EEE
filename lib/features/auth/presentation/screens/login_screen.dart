import 'dart:async';

import 'package:dvcr/core/core.dart';
import 'package:dvcr/features/auth/domain/entities/auth_user.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth_providers.dart';
import '../widgets/auth_canvas.dart';
import '../widgets/auth_login_form_body.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  bool _showPwd = false;
  String? _error;
  bool _resetSent = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    Result<AuthUser> result;
    try {
      result = await ref
          .read(signInProvider)(
            email: _email.text.trim(),
            password: _password.text,
          )
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      result = const Failure(
        NetworkFailure(message: 'Réseau trop lent. Réessaie dans un instant.'),
      );
    }
    if (!mounted) return;
    result.when(
      success: (_) {
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      },
      failure: (e) {
        setState(() => _error = e.messageFr);
      },
    );
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(
        () => _error = 'Indique ton adresse email pour recevoir le lien.',
      );
      return;
    }
    final result = await ref.read(resetPasswordProvider)(email: email);
    if (!mounted) return;
    result.when(
      success: (_) {
        setState(() {
          _resetSent = true;
          _error = null;
        });
      },
      failure: (e) {
        setState(() => _error = e.messageFr);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.canPop(context);
    return AuthCanvas(
      title: 'CONNEXION',
      subtitle: 'Retrouve tes pronos, la tribune et le calendrier.',
      onBack: canPop ? () => Navigator.pop(context) : null,
      child: AuthLoginFormBody(
        formKey: _form,
        email: _email,
        password: _password,
        showPassword: _showPwd,
        loading: _loading,
        error: _error,
        resetSent: _resetSent,
        onTogglePassword: () => setState(() => _showPwd = !_showPwd),
        onSubmit: _submit,
        onResetPassword: _resetPassword,
        onGoRegister: () => Navigator.pushReplacementNamed(context, '/register'),
        onBrowseAsGuest: () => Navigator.of(context)
            .pushNamedAndRemoveUntil('/', (route) => false),
      ),
    );
  }
}

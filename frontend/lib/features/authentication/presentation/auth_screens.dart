import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../../providers/auth_controller.dart';
import '../../../routing/app_router.dart';

String authErrorText(AppLocalizations l10n, AuthError e) => switch (e) {
      AuthError.wrongCredentials => l10n.authErrorWrong,
      AuthError.emailTaken => l10n.authErrorEmailTaken,
      AuthError.invalidInput => l10n.authErrorInvalid,
      AuthError.network => l10n.chatErrorNetwork,
      AuthError.unknown => l10n.chatErrorUnknown,
    };

/// Shared layout for the login and registration forms.
class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final ok = await ref.read(authControllerProvider.notifier).login(_email.text, _password.text);
    if (ok && mounted) context.go(AppRoutes.settings);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = ref.watch(authControllerProvider);

    return _AuthScaffold(
      title: l10n.authLoginTitle,
      children: [
        const Icon(Icons.account_circle, size: 80, color: AppColors.forestGreen),
        const SizedBox(height: 8),
        Text(l10n.authWhy, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(labelText: l10n.authEmail, prefixIcon: const Icon(Icons.email)),
                validator: (v) => (v == null || !v.contains('@')) ? l10n.authEmailInvalid : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(labelText: l10n.authPassword, prefixIcon: const Icon(Icons.lock)),
                validator: (v) => (v == null || v.isEmpty) ? l10n.authPasswordRequired : null,
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
        if (auth.error != null) ...[
          const SizedBox(height: 16),
          Text(authErrorText(l10n, auth.error!), style: const TextStyle(color: AppColors.error)),
        ],
        const SizedBox(height: 24),
        FilledButton(
          onPressed: auth.busy ? null : _submit,
          child: auth.busy
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3))
              : Text(l10n.authLoginButton),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => context.pushReplacement(AppRoutes.register),
          child: Text(l10n.authNoAccount),
        ),
      ],
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _collector = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final ok = await ref.read(authControllerProvider.notifier).register(
          email: _email.text,
          password: _password.text,
          displayName: _name.text,
          isCollector: _collector,
        );
    if (ok && mounted) context.go(AppRoutes.settings);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final auth = ref.watch(authControllerProvider);

    return _AuthScaffold(
      title: l10n.authRegisterTitle,
      children: [
        Text(l10n.authWhy, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: l10n.authName, prefixIcon: const Icon(Icons.person)),
                validator: (v) => (v == null || v.trim().isEmpty) ? l10n.authNameRequired : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: l10n.authEmail, prefixIcon: const Icon(Icons.email)),
                validator: (v) => (v == null || !v.contains('@')) ? l10n.authEmailInvalid : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l10n.authPassword,
                  helperText: l10n.authPasswordRule,
                  prefixIcon: const Icon(Icons.lock),
                ),
                validator: (v) {
                  final p = v ?? '';
                  final ok = p.length >= 8 &&
                      p.contains(RegExp(r'[A-Za-z]')) &&
                      p.contains(RegExp(r'[0-9]'));
                  return ok ? null : l10n.authPasswordRule;
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          value: _collector,
          onChanged: (v) => setState(() => _collector = v),
          title: Text(l10n.authIsCollector),
          secondary: const Icon(Icons.scale_outlined),
          contentPadding: EdgeInsets.zero,
        ),
        if (auth.error != null) ...[
          const SizedBox(height: 8),
          Text(authErrorText(l10n, auth.error!), style: const TextStyle(color: AppColors.error)),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: auth.busy ? null : _submit,
          child: auth.busy
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3))
              : Text(l10n.authRegisterButton),
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: () => context.pushReplacement(AppRoutes.login),
          child: Text(l10n.authHaveAccount),
        ),
      ],
    );
  }
}

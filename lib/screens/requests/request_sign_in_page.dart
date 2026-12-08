import 'package:flutter/material.dart';

import '../../api/api_exception.dart';
import '../../models/user_ref.dart';
import '../../services/request_service.dart';
import '../../theme/app_spacing.dart';
import 'request_display.dart';

Future<UserRef?> showRequestSignIn(
  BuildContext context,
  RequestService service,
) {
  return Navigator.of(context).push<UserRef>(
    MaterialPageRoute(builder: (_) => _RequestSignInPage(service: service)),
  );
}

class _RequestSignInPage extends StatefulWidget {
  const _RequestSignInPage({required this.service});

  final RequestService service;

  @override
  State<_RequestSignInPage> createState() => _RequestSignInPageState();
}

class _RequestSignInPageState extends State<_RequestSignInPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await widget.service.signIn(
        email: _email.text.trim(),
        password: _password.text,
      );
      if (mounted) Navigator.pop(context, user);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.displayMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: !_loading,
      child: Scaffold(
        backgroundColor: requestPageColor,
        appBar: AppBar(title: const Text('Masuk ke Food Rescue')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: requestMobileWidth),
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.extraLarge),
                  children: [
                    Text('Masuk', style: theme.textTheme.headlineMedium),
                    const SizedBox(height: AppSpacing.large),
                    TextFormField(
                      controller: _email,
                      enabled: !_loading,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (value) =>
                          (value ?? '').trim().isEmpty ? 'Isi email.' : null,
                    ),
                    const SizedBox(height: AppSpacing.medium),
                    TextFormField(
                      controller: _password,
                      enabled: !_loading,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Kata sandi',
                      ),
                      validator: (value) =>
                          (value ?? '').isEmpty ? 'Isi kata sandi.' : null,
                      onFieldSubmitted: (_) => _submit(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: AppSpacing.medium),
                      Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.extraLarge),
                    FilledButton(
                      style: requestButtonSize,
                      onPressed: _loading ? null : _submit,
                      child: Text(_loading ? 'Sedang masuk…' : 'Masuk'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

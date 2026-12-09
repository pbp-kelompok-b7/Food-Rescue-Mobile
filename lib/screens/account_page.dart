import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/food_rescue_api.dart';
import '../theme/app_spacing.dart';
import '../widgets/google_button_stub.dart'
    if (dart.library.js_interop) 'package:google_sign_in_web/web_only.dart'
    as google_web;

class AccountPage extends StatefulWidget {
  const AccountPage({
    super.key,
    required this.api,
    this.user,
    this.register = false,
  });

  final FoodRescueApi api;
  final Json? user;
  final bool register;

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  static const _serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );
  static Future<void>? _googleInitialization;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleEvents;
  bool _webGoogleReady = false;
  bool _webGoogleFailed = false;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _register = widget.register;
  Map<String, String> _errors = {};
  String? _error;
  bool _working = false;
  bool _showPassword = false;
  bool get _profile => widget.user != null;

  @override
  void initState() {
    super.initState();
    if (kIsWeb && !_profile && _serverClientId.isNotEmpty) {
      unawaited(_initializeWebGoogle());
    }
    final user = widget.user;
    if (user != null) {
      _name.text = user['display_name'] as String? ?? '';
      _phone.text = user['whatsapp_number'] as String? ?? '';
      _email.text = user['email'] as String? ?? '';
    }
  }

  @override
  void dispose() {
    unawaited(_googleEvents?.cancel());
    for (final controller in [_name, _phone, _email, _password]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_working || !_form.currentState!.validate()) return;
    setState(() {
      _working = true;
      _errors = {};
      _error = null;
    });
    final contact = <String, dynamic>{
      'display_name': _name.text.trim(),
      'whatsapp_number': _phone.text.trim().isEmpty ? null : _phone.text.trim(),
    };
    try {
      if (_profile) {
        final updated = await widget.api.updateProfile(contact);
        if (mounted) Navigator.pop(context, updated);
      } else {
        final email = _email.text.trim();
        final password = _password.text;
        if (_register) {
          await widget.api.register({
            ...contact,
            'email': email,
            'password': password,
          });
        }
        final user = await widget.api.login(email, password);
        if (mounted) Navigator.pop(context, user);
      }
    } on ApiFailure catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _errors = error.fields;
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  String? _required(String? value) =>
      value?.trim().isNotEmpty == true ? null : 'Wajib diisi.';

  bool get _canUseGoogle =>
      !_profile &&
      (kIsWeb || defaultTargetPlatform == TargetPlatform.android);

  Future<void> _initializeWebGoogle() async {
    try {
      final google = GoogleSignIn.instance;
      await (_googleInitialization ??= google.initialize(clientId: _serverClientId));
      if (!mounted) return;
      _googleEvents = google.authenticationEvents.listen((event) {
        if (event is GoogleSignInAuthenticationEventSignIn && mounted && !_working) {
          unawaited(_completeWebGoogle(event.user));
        }
      }, onError: (Object error) {
        if (mounted) setState(() => _error = 'Google Sign-In gagal. Coba lagi atau gunakan email.');
      });
      setState(() => _webGoogleReady = true);
    } catch (_) {
      if (mounted) setState(() => _webGoogleFailed = true);
    }
  }

  Future<void> _completeWebGoogle(GoogleSignInAccount account) async {
    if (_working || !mounted) return;
    setState(() {
      _working = true;
      _error = null;
      _errors = {};
    });
    try {
      final credential = account.authentication.idToken;
      if (credential == null) {
        throw const ApiFailure('Google tidak mengembalikan kredensial masuk.');
      }
      final user = await widget.api.loginWithGoogle(credential);
      if (mounted) Navigator.pop(context, user);
    } on ApiFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Google Sign-In gagal. Coba lagi atau gunakan email.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _google() async {
    if (_working) return;
    if (_serverClientId.isEmpty) {
      setState(() => _error = 'Google Sign-In belum dikonfigurasi. Gunakan email dan kata sandi.');
      return;
    }
    setState(() {
      _working = true;
      _error = null;
      _errors = {};
    });
    try {
      final google = GoogleSignIn.instance;
      await (_googleInitialization ??= google.initialize(
        serverClientId: _serverClientId,
      ));
      final account = await google.authenticate();
      final credential = account.authentication.idToken;
      if (credential == null) {
        throw const ApiFailure('Google tidak mengembalikan kredensial masuk.');
      }
      final user = await widget.api.loginWithGoogle(credential);
      if (mounted) Navigator.pop(context, user);
    } on GoogleSignInException catch (error) {
      if (mounted && error.code != GoogleSignInExceptionCode.canceled) {
        setState(
          () => _error = 'Google Sign-In gagal. Coba lagi atau gunakan email.',
        );
      }
    } on ApiFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _profile
        ? 'Profil dan kontak'
        : _register
        ? 'Buat akun'
        : 'Selamat datang kembali';
    return Scaffold(
      appBar: AppBar(title: const Text('food rescue')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.large),
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineLarge),
            const SizedBox(height: 8),
            Text(
              _profile
                  ? 'Atur profil dan kontak untuk reservasi.'
                  : _register
                  ? 'Mulai berbagi dan menemukan resource.'
                  : 'Masuk untuk melanjutkan aktivitasmu.',
            ),
            const SizedBox(height: 24),
            if (_canUseGoogle) ...[
              if (kIsWeb && _webGoogleReady)
                IgnorePointer(
                  ignoring: _working,
                  child: Opacity(
                    opacity: _working ? 0.5 : 1,
                    child: Center(child: google_web.renderButton()),
                  ),
                )
              else
              OutlinedButton.icon(
                onPressed: _working || (kIsWeb && _serverClientId.isNotEmpty && !_webGoogleFailed)
                    ? null
                    : kIsWeb
                    ? () => setState(() => _error = _serverClientId.isEmpty
                        ? 'Google Sign-In belum dikonfigurasi. Gunakan email dan kata sandi.'
                        : 'Google Sign-In gagal dimuat. Muat ulang halaman atau gunakan email.')
                    : _google,
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                icon: Image.asset(
                  'assets/design/google.png',
                  width: 18,
                  height: 18,
                ),
                label: const Text('Lanjutkan dengan Google'),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('atau gunakan email'),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
              ),
            ],
            Form(
              key: _form,
              child: Column(
                spacing: 16,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_profile || _register)
                    TextFormField(
                      controller: _name,
                      validator: _required,
                      maxLength: 100,
                      decoration: InputDecoration(
                        labelText: 'Nama',
                        errorText: _errors['display_name'],
                      ),
                    ),
                  TextFormField(
                    controller: _email,
                    readOnly: _profile,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    validator: (value) =>
                        RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                            .hasMatch(value?.trim() ?? '')
                        ? null
                        : 'Masukkan email yang valid.',
                    decoration: InputDecoration(
                      labelText: 'Email',
                      hintText: 'nama@contoh.com',
                      errorText: _errors['email'],
                    ),
                  ),
                  if (!_profile)
                    TextFormField(
                      controller: _password,
                      obscureText: !_showPassword,
                      maxLength: 128,
                      validator: (value) =>
                          _register && (value?.length ?? 0) < 8
                          ? 'Gunakan minimal 8 karakter.'
                          : _required(value),
                      decoration: InputDecoration(
                        labelText: 'Kata sandi',
                        errorText: _errors['password'],
                        suffixIcon: IconButton(
                          tooltip: _showPassword
                              ? 'Sembunyikan kata sandi'
                              : 'Tampilkan kata sandi',
                          onPressed: () =>
                              setState(() => _showPassword = !_showPassword),
                          icon: Icon(
                            _showPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                        ),
                      ),
                    ),
                  if (_profile || _register)
                    TextFormField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      validator: (value) =>
                          (value?.trim().isEmpty ?? true) ||
                              RegExp(r'^\+[1-9][0-9]{7,14}$')
                                  .hasMatch(value!.trim())
                          ? null
                          : 'Gunakan format internasional, misalnya +628123456789.',
                      decoration: InputDecoration(
                        labelText: 'WhatsApp (opsional)',
                        errorText: _errors['whatsapp_number'],
                      ),
                    ),
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  FilledButton(
                    onPressed: _working ? null : _submit,
                    child: Text(
                      _working
                          ? 'Memproses…'
                          : _profile
                          ? 'Simpan profil'
                          : _register
                          ? 'Daftar'
                          : 'Masuk',
                    ),
                  ),
                  if (!_profile)
                    TextButton(
                      onPressed: _working
                          ? null
                          : () => setState(() {
                              _register = !_register;
                              _errors = {};
                              _error = null;
                            }),
                      child: Text(
                        _register
                            ? 'Sudah punya akun? Masuk'
                            : 'Belum punya akun? Daftar',
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

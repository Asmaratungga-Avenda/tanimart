import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_palette.dart';
import '../core/theme/app_tokens.dart';
import '../providers/auth_provider.dart';
import '../providers/login_form_provider.dart';
import '../widgets/app/app_logo.dart';
import '../widgets/status/inline_banner.dart';
import '../widgets/app/morph_action_button.dart';
import '../widgets/motion/spring_press.dart';
import '../widgets/motion/staggered_entrance.dart';

const _demoAdminEmail = 'Admin@tokotani.com';
const _demoCustomerEmail = 'User@tokotani.com';
const _demoPassword = 'password';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => LoginFormProvider(ctx.read<AuthProvider>()),
      child: const _LoginView(),
    );
  }
}

class _LoginView extends StatefulWidget {
  const _LoginView();

  @override
  State<_LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<_LoginView> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  /// Mengembalikan `true` hanya bila server menerima kredensial, sehingga
  /// tombol tidak pernah menampilkan status sukses palsu.
  Future<bool> _submit() async {
    final auth = context.read<AuthProvider>();
    final form = context.read<LoginFormProvider>();
    if (auth.isSubmitting) return false;
    if (!(_formKey.currentState?.validate() ?? false)) return false;
    FocusScope.of(context).unfocus();

    final email = _email.text.trim();
    if (form.registerMode) {
      return auth.register(_name.text.trim(), email, _password.text);
    }
    return auth.signIn(email, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final form = context.watch<LoginFormProvider>();
    final palette = context.palette;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const _LoginBackground(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const pagePadding = EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 24,
                );

                return SingleChildScrollView(
                  padding: pagePadding,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: (constraints.maxHeight - pagePadding.vertical)
                          .clamp(0, double.infinity),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const _LoginLogo(),
                          const SizedBox(height: 28),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 420),
                            child: StaggeredEntrance(
                              playKey: 'login-card',
                              child: _LoginForm(
                                formKey: _formKey,
                                nameController: _name,
                                emailController: _email,
                                passwordController: _password,
                                confirmController: _confirm,
                                registerMode: form.registerMode,
                                obscurePassword: form.obscurePassword,
                                auth: auth,
                                onTogglePassword: form.togglePasswordVisibility,
                                onToggleMode: form.toggleMode,
                                onUseDemoCredentials: _useDemoCredentials,
                                onSubmit: _submit,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
      backgroundColor: palette.background,
    );
  }

  void _useDemoCredentials(String email, String password) {
    _email.value = TextEditingValue(
      text: email,
      selection: TextSelection.collapsed(offset: email.length),
    );
    _password.value = TextEditingValue(
      text: password,
      selection: TextSelection.collapsed(offset: password.length),
    );
  }
}

class _LoginBackground extends StatelessWidget {
  const _LoginBackground();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ClipRect(
      child: Stack(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [palette.beige, palette.background, palette.accentSoft],
                stops: const [0, 0.55, 1],
              ),
            ),
            child: const SizedBox.expand(),
          ),
          Positioned(
            top: -70,
            right: -50,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                color: palette.brand.withValues(alpha: 0.06),
                shape: BoxShape.circle,
              ),
            ),
          ),
          Positioned(
            bottom: -90,
            left: -60,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                color: BrandColors.lime.withValues(alpha: 0.18),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginLogo extends StatelessWidget {
  const _LoginLogo();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      image: true,
      label: 'Logo TaniMart',
      child: const ExcludeSemantics(child: AppLogo(size: 52)),
    );
  }
}

class _LoginForm extends StatelessWidget {
  const _LoginForm({
    required this.formKey,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmController,
    required this.registerMode,
    required this.obscurePassword,
    required this.auth,
    required this.onTogglePassword,
    required this.onToggleMode,
    required this.onUseDemoCredentials,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final bool registerMode;
  final bool obscurePassword;
  final AuthProvider auth;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleMode;
  final void Function(String email, String password) onUseDemoCredentials;
  final Future<bool> Function() onSubmit;

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fieldErrors = auth.fieldErrors;
    final palette = context.palette;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.xl + 2),
        boxShadow: [
          BoxShadow(
            color: palette.shadow,
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Card(
        color: palette.card,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl + 2),
          side: BorderSide(color: palette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl + 2),
          child: Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  registerMode ? 'Buat Akun TaniMart' : 'Selamat Datang',
                  textAlign: TextAlign.center,
                  style: text.headlineSmall?.copyWith(
                    color: palette.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs + 2),
                Text(
                  registerMode
                      ? 'Daftar untuk mulai berbelanja'
                      : 'Masuk ke akun TaniMart Anda',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                if (auth.errorMessage != null) ...[
                  InlineBanner(message: auth.errorMessage!),
                  const SizedBox(height: AppSpacing.lg),
                ],
                if (registerMode) ...[
                  TextFormField(
                    controller: nameController,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    autofillHints: const [AutofillHints.name],
                    decoration: InputDecoration(
                      labelText: 'Nama Lengkap',
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                      errorText: fieldErrors['name'],
                    ),
                    validator: (value) =>
                        (value == null || value.trim().isEmpty)
                        ? 'Nama wajib diisi'
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                TextFormField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: 'Email',
                    prefixIcon: const Icon(Icons.mail_outline_rounded),
                    errorText: fieldErrors['email'],
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (email.isEmpty) return 'Email wajib diisi';
                    if (!_emailPattern.hasMatch(email)) {
                      return 'Format email tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.lg),
                TextFormField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  textInputAction: registerMode
                      ? TextInputAction.next
                      : TextInputAction.done,
                  onFieldSubmitted: (_) {
                    if (!registerMode) onSubmit();
                  },
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Kata Sandi',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    errorText: fieldErrors['password'],
                    suffixIcon: IconButton(
                      tooltip: obscurePassword
                          ? 'Tampilkan kata sandi'
                          : 'Sembunyikan kata sandi',
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: onTogglePassword,
                    ),
                  ),
                  validator: (value) {
                    final password = value ?? '';
                    if (password.isEmpty) return 'Kata sandi wajib diisi';
                    if (registerMode && password.length < 8) {
                      return 'Kata sandi minimal 8 karakter';
                    }
                    return null;
                  },
                ),
                if (registerMode) ...[
                  const SizedBox(height: AppSpacing.lg),
                  TextFormField(
                    controller: confirmController,
                    obscureText: obscurePassword,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => onSubmit(),
                    decoration: const InputDecoration(
                      labelText: 'Ulangi Kata Sandi',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                    validator: (value) => value != passwordController.text
                        ? 'Kata sandi tidak sama'
                        : null,
                  ),
                ],
                if (!registerMode && kDebugMode) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Akun demo non-production',
                    style: text.bodySmall?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      OutlinedButton.icon(
                        key: const ValueKey('demo-admin-login'),
                        onPressed: () => onUseDemoCredentials(
                          _demoAdminEmail,
                          _demoPassword,
                        ),
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: const Text('Isi Admin'),
                      ),
                      OutlinedButton.icon(
                        key: const ValueKey('demo-customer-login'),
                        onPressed: () => onUseDemoCredentials(
                          _demoCustomerEmail,
                          _demoPassword,
                        ),
                        icon: const Icon(Icons.person_outline_rounded),
                        label: const Text('Isi Pelanggan'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.xxl),
                MorphActionButton(
                  label: registerMode ? 'Daftar Sekarang' : 'Login',
                  loadingLabel: registerMode ? 'Mendaftarkan' : 'Memeriksa',
                  successLabel: registerMode ? 'Akun dibuat' : 'Berhasil masuk',
                  enabled: !auth.isSubmitting,
                  onPressed: onSubmit,
                ),
                const SizedBox(height: AppSpacing.sm),
                SpringPress(
                  scale: 0.98,
                  enabled: !auth.isSubmitting,
                  child: TextButton(
                    onPressed: auth.isSubmitting ? null : onToggleMode,
                    child: Text(
                      registerMode
                          ? 'Sudah punya akun? Masuk'
                          : 'Belum memiliki akun? Daftar',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

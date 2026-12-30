import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/auth_controller.dart';
import '../state/calendar_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';

enum AuthMode { signIn, signUp }

/// Full-screen sign-in / sign-up experience shown whenever no local account
/// is signed in. Wide layouts pair a dark editorial brand panel with the form;
/// phones and tablets get a focused single-column layout.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  late final TextEditingController _confirmController;

  late AuthMode _mode;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _rememberMe = true;
  bool _submitting = false;
  String? _error;

  bool get _isSignUp => _mode == AuthMode.signUp;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthController>();
    _mode = auth.hasAccounts ? AuthMode.signIn : AuthMode.signUp;
    _nameController = TextEditingController();
    _emailController = TextEditingController(
      text: auth.hasAccounts ? (auth.lastEmail ?? '') : '',
    );
    _passwordController = TextEditingController()
      ..addListener(_onPasswordChanged);
    _confirmController = TextEditingController();
  }

  @override
  void dispose() {
    _passwordController.removeListener(_onPasswordChanged);
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _onPasswordChanged() {
    if (_isSignUp && mounted) setState(() {});
  }

  void _switchMode(AuthMode mode) {
    if (_submitting || _mode == mode) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = mode;
      _error = null;
      _passwordController.clear();
      _confirmController.clear();
      _obscurePassword = true;
      _obscureConfirm = true;
      _rememberMe = true;
      // A fresh key clears any validation messages from the previous form.
      _formKey = GlobalKey<FormState>();
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = context.read<AuthController>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _submitting = true);

    final AuthResult result;
    if (_isSignUp) {
      result = await auth.signUp(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
    } else {
      result = await auth.logIn(
        email: _emailController.text,
        password: _passwordController.text,
        rememberMe: _rememberMe,
      );
    }
    if (!mounted) return;

    if (result.success) {
      final firstName = auth.currentUser?.firstName ?? 'friend';
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            _isSignUp
                ? 'Welcome to CalendarCraft, $firstName!'
                : 'Welcome back, $firstName!',
          ),
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    setState(() {
      _submitting = false;
      _error = result.message ?? 'Something went wrong. Please try again.';
    });
  }

  void _toggleTheme() {
    final calendar = context.read<CalendarController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    calendar.toggleColorScheme(isDark);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.canvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 980;
          final panel = _AuthPanel(
            formKey: _formKey,
            mode: _mode,
            isSubmitting: _submitting,
            error: _error,
            obscurePassword: _obscurePassword,
            obscureConfirm: _obscureConfirm,
            rememberMe: _rememberMe,
            nameController: _nameController,
            emailController: _emailController,
            passwordController: _passwordController,
            confirmController: _confirmController,
            showBrandHeader: !wide,
            onModeChanged: _switchMode,
            onTogglePassword: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            onToggleConfirm: () =>
                setState(() => _obscureConfirm = !_obscureConfirm),
            onRememberChanged: (value) =>
                setState(() => _rememberMe = value ?? false),
            onSubmit: _submit,
            onToggleTheme: _toggleTheme,
          );

          if (!wide) return panel;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(flex: 11, child: _AuthHero()),
              Expanded(flex: 10, child: panel),
            ],
          );
        },
      ),
    );
  }
}

// ── Brand hero (wide layouts) ────────────────────────────────────────────────

class _AuthHero extends StatelessWidget {
  const _AuthHero();

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Brand.sidebarTop, Brand.sidebar],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned(
              top: -150,
              right: -120,
              child: _Glow(color: Color(0xFF5B5BD6), size: 420, alpha: 0.34),
            ),
            const Positioned(
              bottom: -180,
              left: -140,
              child: _Glow(color: Color(0xFFF26B5B), size: 420, alpha: 0.14),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(48, 40, 44, 34),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compactHeight = constraints.maxHeight < 650;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            BrandMark(size: 40, radius: 12),
                            SizedBox(width: 11),
                            BrandWordmark(
                              fontSize: 21,
                              accentColor: Brand.sidebarAccent,
                            ),
                          ],
                        ),
                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const _HeroBadge(),
                                  const SizedBox(height: 22),
                                  Text.rich(
                                    TextSpan(
                                      children: [
                                        const TextSpan(text: 'Make room for\n'),
                                        TextSpan(
                                          text: 'what matters.',
                                          style: TextStyle(
                                            fontStyle: FontStyle.italic,
                                            color: Brand.sidebarAccent,
                                          ),
                                        ),
                                      ],
                                    ),
                                    style: const TextStyle(
                                      fontFamily: 'InstrumentSerif',
                                      fontSize: 56,
                                      height: 0.98,
                                      fontWeight: FontWeight.w400,
                                      letterSpacing: -0.4,
                                      color: Brand.sidebarText,
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 390),
                                    child: Text(
                                      'A calmer calendar for your work, your rituals, and everything in between.',
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.5,
                                        fontWeight: FontWeight.w500,
                                        color: Brand.sidebarMuted.withValues(alpha: 0.96),
                                      ),
                                    ),
                                  ),
                                  if (!compactHeight) ...[
                                    const SizedBox(height: 30),
                                    const _HeroPreview(),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        const _HeroFooter(),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size, required this.alpha});

  final Color color;
  final double size;
  final double alpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)],
        ),
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  const _HeroBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: 13, color: Brand.sidebarAccent),
          SizedBox(width: 6),
          Text(
            'Offline-first planning',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              color: Brand.sidebarText,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPreview extends StatelessWidget {
  const _HeroPreview();

  @override
  Widget build(BuildContext context) {
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const dates = ['28', '29', '30', '31', '1', '2', '3'];
    return Container(
      constraints: const BoxConstraints(maxWidth: 400),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'This week',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Brand.sidebarText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Dec 28 – Jan 3',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Brand.sidebarMuted.withValues(alpha: 0.95),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        days[i],
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: i == 1
                              ? Brand.sidebarAccent
                              : Brand.sidebarMuted.withValues(alpha: 0.7),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Container(
                        width: 27,
                        height: 27,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: i == 1 ? Brand.primaryGradient : null,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          dates[i],
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: i == 1
                                ? Colors.white
                                : Brand.sidebarMuted.withValues(alpha: 0.95),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 13),
          const _PreviewEvent(
            color: Color(0xFF8B8CFA),
            title: 'Team standup',
            time: '09:30',
          ),
          const SizedBox(height: 7),
          const _PreviewEvent(
            color: Color(0xFFF26B5B),
            title: 'Deep work block',
            time: '11:00',
          ),
          const SizedBox(height: 7),
          const _PreviewEvent(
            color: Color(0xFF2BB79A),
            title: 'Yoga flow',
            time: '18:00',
          ),
        ],
      ),
    );
  }
}

class _PreviewEvent extends StatelessWidget {
  const _PreviewEvent({
    required this.color,
    required this.title,
    required this.time,
  });

  final Color color;
  final String title;
  final String time;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 22,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Brand.sidebarText,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            time,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
              color: Brand.sidebarMuted.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroFooter extends StatelessWidget {
  const _HeroFooter();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 18,
      runSpacing: 8,
      children: const [
        _HeroPoint(icon: Icons.lock_outline_rounded, label: 'Private by design'),
        _HeroPoint(icon: Icons.cloud_off_outlined, label: 'Works offline'),
        _HeroPoint(icon: Icons.favorite_outline_rounded, label: 'No subscriptions'),
      ],
    );
  }
}

class _HeroPoint extends StatelessWidget {
  const _HeroPoint({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Brand.sidebarMuted),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: Brand.sidebarMuted.withValues(alpha: 0.95),
          ),
        ),
      ],
    );
  }
}

// ── Form panel ───────────────────────────────────────────────────────────────

class _AuthPanel extends StatelessWidget {
  const _AuthPanel({
    required this.formKey,
    required this.mode,
    required this.isSubmitting,
    required this.error,
    required this.obscurePassword,
    required this.obscureConfirm,
    required this.rememberMe,
    required this.nameController,
    required this.emailController,
    required this.passwordController,
    required this.confirmController,
    required this.showBrandHeader,
    required this.onModeChanged,
    required this.onTogglePassword,
    required this.onToggleConfirm,
    required this.onRememberChanged,
    required this.onSubmit,
    required this.onToggleTheme,
  });

  final GlobalKey<FormState> formKey;
  final AuthMode mode;
  final bool isSubmitting;
  final String? error;
  final bool obscurePassword;
  final bool obscureConfirm;
  final bool rememberMe;
  final TextEditingController nameController;
  final TextEditingController emailController;
  final TextEditingController passwordController;
  final TextEditingController confirmController;
  final bool showBrandHeader;
  final ValueChanged<AuthMode> onModeChanged;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirm;
  final ValueChanged<bool?> onRememberChanged;
  final VoidCallback onSubmit;
  final VoidCallback onToggleTheme;

  bool get _isSignUp => mode == AuthMode.signUp;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = context.isDark;
    return ColoredBox(
      color: colors.canvas,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth < 420 ? 20.0 : 36.0;
            return SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: horizontal,
                vertical: 18,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 36).clamp(0.0, 2000.0),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 470),
                    child: Container(
                      padding: EdgeInsets.all(
                        constraints.maxWidth < 420 ? 22 : 28,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: colors.border),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDark ? 0.26 : 0.055,
                            ),
                            blurRadius: 32,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                        Row(
                          children: [
                            if (showBrandHeader) ...[
                              const BrandMark(size: 34, radius: 11),
                              const SizedBox(width: 10),
                              Expanded(
                                child: BrandWordmark(
                                  fontSize: 18.5,
                                  color: colors.textPrimary,
                                  accentColor: colors.primary,
                                ),
                              ),
                            ] else
                              const Spacer(),
                            _ThemeButton(
                              isDark: isDark,
                              onTap: onToggleTheme,
                            ),
                          ],
                        ),
                        SizedBox(height: showBrandHeader ? 30 : 18),
                        _ModeSwitch(
                          mode: mode,
                          enabled: !isSubmitting,
                          onChanged: onModeChanged,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          _isSignUp ? 'Create your account.' : 'Welcome back.',
                          style: TextStyle(
                            fontFamily: 'InstrumentSerif',
                            fontSize: 40,
                            height: 1.02,
                            fontWeight: FontWeight.w400,
                            letterSpacing: -0.3,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isSignUp
                              ? 'A calm home for your events, plans and rituals — ready in seconds.'
                              : 'Sign in to pick up right where you left off.',
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.5,
                            fontWeight: FontWeight.w500,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Form(
                          key: formKey,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_isSignUp) ...[
                                _FieldLabel('Full name'),
                                const SizedBox(height: 7),
                                TextFormField(
                                  key: const Key('auth-name'),
                                  controller: nameController,
                                  enabled: !isSubmitting,
                                  textInputAction: TextInputAction.next,
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [AutofillHints.name],
                                  validator: AuthController.validateName,
                                  style: _fieldStyle(colors),
                                  decoration: _fieldDecoration(
                                    context,
                                    hint: 'Alex Morgan',
                                    icon: Icons.person_outline_rounded,
                                  ),
                                ),
                                const SizedBox(height: 14),
                              ],
                              _FieldLabel('Email address'),
                              const SizedBox(height: 7),
                              TextFormField(
                                key: const Key('auth-email'),
                                controller: emailController,
                                enabled: !isSubmitting,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                autofillHints: const [AutofillHints.email],
                                validator: AuthController.validateEmail,
                                style: _fieldStyle(colors),
                                decoration: _fieldDecoration(
                                  context,
                                  hint: 'you@example.com',
                                  icon: Icons.alternate_email_rounded,
                                ),
                              ),
                              const SizedBox(height: 14),
                              _FieldLabel('Password'),
                              const SizedBox(height: 7),
                              TextFormField(
                                key: const Key('auth-password'),
                                controller: passwordController,
                                enabled: !isSubmitting,
                                obscureText: obscurePassword,
                                textInputAction: _isSignUp
                                    ? TextInputAction.next
                                    : TextInputAction.done,
                                autofillHints: [
                                  _isSignUp
                                      ? AutofillHints.newPassword
                                      : AutofillHints.password,
                                ],
                                validator: (value) =>
                                    AuthController.validatePassword(
                                      value,
                                      forSignUp: _isSignUp,
                                    ),
                                onFieldSubmitted: _isSignUp
                                    ? null
                                    : (_) => onSubmit(),
                                style: _fieldStyle(colors),
                                decoration: _fieldDecoration(
                                  context,
                                  hint: _isSignUp
                                      ? 'At least 8 characters'
                                      : 'Enter your password',
                                  icon: Icons.lock_outline_rounded,
                                ).copyWith(
                                  suffixIcon: IconButton(
                                    tooltip: obscurePassword
                                        ? 'Show password'
                                        : 'Hide password',
                                    onPressed: isSubmitting
                                        ? null
                                        : onTogglePassword,
                                    icon: Icon(
                                      obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                      size: 19,
                                    ),
                                  ),
                                ),
                              ),
                              if (_isSignUp) ...[
                                const SizedBox(height: 10),
                                _PasswordStrength(password: passwordController.text),
                                const SizedBox(height: 14),
                                _FieldLabel('Confirm password'),
                                const SizedBox(height: 7),
                                TextFormField(
                                  key: const Key('auth-confirm'),
                                  controller: confirmController,
                                  enabled: !isSubmitting,
                                  obscureText: obscureConfirm,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.newPassword],
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Confirm your password.';
                                    }
                                    if (value != passwordController.text) {
                                      return 'Passwords do not match.';
                                    }
                                    return null;
                                  },
                                  onFieldSubmitted: (_) => onSubmit(),
                                  style: _fieldStyle(colors),
                                  decoration: _fieldDecoration(
                                    context,
                                    hint: 'Type it again',
                                    icon: Icons.verified_user_outlined,
                                  ).copyWith(
                                    suffixIcon: IconButton(
                                      tooltip: obscureConfirm
                                          ? 'Show password'
                                          : 'Hide password',
                                      onPressed: isSubmitting
                                          ? null
                                          : onToggleConfirm,
                                      icon: Icon(
                                        obscureConfirm
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        size: 19,
                                      ),
                                    ),
                                  ),
                                ),
                              ] else ...[
                                const SizedBox(height: 4),
                                _RememberMe(
                                  value: rememberMe,
                                  enabled: !isSubmitting,
                                  onChanged: onRememberChanged,
                                ),
                              ],
                              if (error != null) ...[
                                const SizedBox(height: 14),
                                _ErrorBanner(message: error!),
                              ],
                              const SizedBox(height: 18),
                              _AuthSubmitButton(
                                key: const Key('auth-submit'),
                                label: _isSignUp
                                    ? 'Create account'
                                    : 'Sign in',
                                icon: _isSignUp
                                    ? Icons.arrow_forward_rounded
                                    : Icons.login_rounded,
                                busy: isSubmitting,
                                onTap: onSubmit,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        _LocalNote(isSignUp: _isSignUp),
                        const SizedBox(height: 10),
                        Center(
                          child: TextButton(
                            key: Key(
                              _isSignUp
                                  ? 'auth-switch-to-signin'
                                  : 'auth-switch-to-signup',
                            ),
                            onPressed: isSubmitting
                                ? null
                                : () => onModeChanged(
                                    _isSignUp ? AuthMode.signIn : AuthMode.signUp,
                                  ),
                            style: TextButton.styleFrom(
                              foregroundColor: colors.textSecondary,
                              textStyle: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: _isSignUp
                                        ? 'Already have an account? '
                                        : 'New to CalendarCraft? ',
                                  ),
                                  TextSpan(
                                    text: _isSignUp ? 'Sign in' : 'Create an account',
                                    style: TextStyle(
                                      color: colors.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ));
          },
        ),
      ),
    );
  }

  TextStyle _fieldStyle(CalendarColors colors) {
    return TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: colors.textPrimary,
    );
  }

  InputDecoration _fieldDecoration(
    BuildContext context, {
    required String hint,
    required IconData icon,
  }) {
    final colors = context.colors;
    return InputDecoration(
      hintText: hint,
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: 13, right: 9),
        child: Icon(icon, size: 19, color: colors.textTertiary),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
      suffixIconConstraints: const BoxConstraints(minWidth: 42, minHeight: 42),
    );
  }
}

class _ThemeButton extends StatelessWidget {
  const _ThemeButton({required this.isDark, required this.onTap});

  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tooltip = isDark ? 'Switch to light mode' : 'Switch to dark mode';
    return Tooltip(
      message: tooltip,
      child: Material(
        color: colors.surface,
        shape: CircleBorder(side: BorderSide(color: colors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('auth-theme-toggle'),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
              size: 19,
              color: colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.mode,
    required this.enabled,
    required this.onChanged,
  });

  final AuthMode mode;
  final bool enabled;
  final ValueChanged<AuthMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTab(
              key: const Key('auth-mode-signin'),
              label: 'Sign in',
              icon: Icons.login_rounded,
              selected: mode == AuthMode.signIn,
              enabled: enabled,
              onTap: () => onChanged(AuthMode.signIn),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModeTab(
              key: const Key('auth-mode-signup'),
              label: 'Create account',
              icon: Icons.person_add_alt_1_rounded,
              selected: mode == AuthMode.signUp,
              enabled: enabled,
              onTap: () => onChanged(AuthMode.signUp),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(10);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.surface : Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled && !selected ? onTap : null,
          child: Container(
            height: 38,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: context.isDark ? 0.28 : 0.06,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 15.5,
                  color: selected ? colors.primary : colors.textSecondary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? colors.textPrimary : colors.textSecondary,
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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.1,
        color: context.colors.textSecondary,
      ),
    );
  }
}

class _PasswordStrength extends StatelessWidget {
  const _PasswordStrength({required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final score = AuthController.passwordStrength(password);
    final active = password.isEmpty ? 0 : score;
    final labels = ['', 'Weak', 'Fair', 'Good', 'Strong'];
    final color = switch (score) {
      1 => colors.danger,
      2 => const Color(0xFFE29A0F),
      3 => colors.primary,
      _ => colors.success,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i < active
                        ? color
                        : colors.border.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
            const SizedBox(width: 9),
            SizedBox(
              width: 42,
              child: Text(
                active == 0 ? '' : labels[active],
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: active == 0 ? colors.textTertiary : color,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Use 8+ characters with at least one letter and one number.',
          style: TextStyle(
            fontSize: 11,
            height: 1.35,
            fontWeight: FontWeight.w500,
            color: colors.textTertiary,
          ),
        ),
      ],
    );
  }
}

class _RememberMe extends StatelessWidget {
  const _RememberMe({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final bool value;
  final bool enabled;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Align(
      alignment: Alignment.centerLeft,
      child: InkWell(
        onTap: enabled ? () => onChanged(!value) : null,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.only(right: 8, top: 2, bottom: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 24,
                height: 28,
                child: Checkbox(
                  key: const Key('auth-remember'),
                  value: value,
                  onChanged: enabled ? onChanged : null,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  activeColor: colors.primary,
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'Keep me signed in on this device',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: colors.danger.withValues(alpha: context.isDark ? 0.16 : 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.danger.withValues(alpha: 0.28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(Icons.error_outline_rounded, size: 17, color: colors.danger),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: colors.danger,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthSubmitButton extends StatelessWidget {
  const _AuthSubmitButton({
    super.key,
    required this.label,
    required this.icon,
    required this.busy,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      enabled: !busy,
      label: busy ? 'Please wait' : label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Brand.indigo.withValues(alpha: busy ? 0.14 : 0.3),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              gradient: Brand.primaryGradient,
              borderRadius: radius,
            ),
            child: InkWell(
              onTap: busy ? null : onTap,
              child: SizedBox(
                height: 50,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (busy)
                        const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      else
                        Icon(icon, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          busy ? 'One moment…' : label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.1,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LocalNote extends StatelessWidget {
  const _LocalNote({required this.isSignUp});

  final bool isSignUp;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceMuted.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.shield_outlined, size: 16, color: colors.success),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isSignUp
                  ? 'Your account lives only on this device. Passwords are hashed and nothing is uploaded.'
                  : 'Your account and events stay on this device. Nothing is sent to the cloud.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: colors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

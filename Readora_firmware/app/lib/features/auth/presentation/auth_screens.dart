import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/tokens.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/firebase/firebase_setup.dart';
import '../../../core/strings/app_strings.dart';
import '../application/auth_actions.dart';
import '../application/auth_providers.dart';
import '../application/preview_session.dart';
import '../domain/auth_validation.dart';
import 'onboarding_screen.dart';

enum AuthFormMode { signIn, admin, register, reset }

class AuthFormScreen extends ConsumerStatefulWidget {
  const AuthFormScreen({
    super.key,
    required this.mode,
    this.returnToAdmin = false,
  });
  final AuthFormMode mode;
  final bool returnToAdmin;

  @override
  ConsumerState<AuthFormScreen> createState() => _AuthFormScreenState();
}

class _AuthFormScreenState extends ConsumerState<AuthFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false, _resetSent = false;
  String? _error;

  bool get _register => widget.mode == AuthFormMode.register;
  bool get _reset => widget.mode == AuthFormMode.reset;
  bool get _login => widget.mode == AuthFormMode.signIn;
  bool get _admin => widget.mode == AuthFormMode.admin;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _perform(Future<void> Function() request) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await request();
    } on AppException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) setState(() => _error = AppStrings.authUnavailable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (!_resetSent && !(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final actions = ref.read(authActionsProvider);
    await _perform(() async {
      final email = _email.text.trim();
      if (_reset) {
        await actions.resetPassword(email);
        if (mounted) setState(() => _resetSent = true);
      } else if (_register) {
        await actions.register(_name.text, email, _password.text);
      } else if (_admin) {
        await actions.signInAsAdmin(email, _password.text);
      } else {
        await actions.signIn(email, _password.text);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final actions = ref.read(authActionsProvider);
    final layout = _AuthLayout(
      title: _login || _admin
          ? null
          : _register
          ? AppStrings.createAccount
          : AppStrings.forgotTitle,
      center: _resetSent,
      footer: _login || _admin
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_login)
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text(AppStrings.noAccount),
                      TextButton(
                        style: _authLinkStyle,
                        onPressed: _busy
                            ? null
                            : () => context.push('/register'),
                        child: const Text(AppStrings.createAccount),
                      ),
                    ],
                  ),
                TextButton(
                  style: _authLinkStyle,
                  onPressed: _busy
                      ? null
                      : _admin
                      ? () => context.go('/login')
                      : () => context.push('/login/admin'),
                  child: Text(
                    _admin ? AppStrings.backToSignIn : AppStrings.adminSignIn,
                  ),
                ),
                if (_login && !FirebaseSetup.requested && previewEnabled)
                  TextButton(
                    onPressed: _busy ? null : () => context.push('/preview'),
                    child: const Text(AppStrings.openDemo),
                  ),
              ],
            )
          : null,
      children: _resetSent
          ? [
              _StatusIcon(
                icon: Symbols.mail,
                color: theme.colorScheme.primary,
                background: theme.colorScheme.primaryContainer,
              ),
              const SizedBox(height: AppTokens.space16),
              Text(AppStrings.checkInbox, style: theme.textTheme.titleLarge),
              const SizedBox(height: AppTokens.space12),
              Text(
                AppStrings.resetSent(_email.text.trim()),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge,
              ),
              if (_error != null) _ErrorText(_error!),
              const SizedBox(height: AppTokens.space32),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () {
                        if (widget.returnToAdmin && context.canPop()) {
                          context.pop();
                        } else {
                          context.go(
                            widget.returnToAdmin ? '/login/admin' : '/login',
                          );
                        }
                      },
                child: const Text(AppStrings.backToSignIn),
              ),
              TextButton.icon(
                onPressed: _busy ? null : _submit,
                icon: const Icon(Symbols.refresh),
                label: const Text(AppStrings.resendLink),
              ),
            ]
          : [
              if (_login || _admin) ...[
                if (_login)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => context.push(OnboardingScreen.replayPath),
                      icon: const Icon(Symbols.menu_book_rounded),
                      label: const Text(AppStrings.onboardingReplay),
                    ),
                  )
                else
                  const SizedBox(height: AppTokens.space32 + AppTokens.space8),
                Text(
                  AppStrings.appName,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontFamily: 'Literata',
                    fontSize: AppTokens.authSplashTitleSize,
                    height: 38 / 30,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: AppTokens.space4),
                Text(
                  _admin ? AppStrings.adminSignIn : AppStrings.tagline,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppTokens.space24),
              ],
              if (_reset) ...[
                Text(
                  AppStrings.resetDescription,
                  style: theme.textTheme.bodyLarge,
                ),
                const SizedBox(height: AppTokens.space16),
              ],
              Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_register) ...[
                        _AuthField(
                          label: AppStrings.displayName,
                          controller: _name,
                          autofill: AutofillHints.name,
                          validator: AuthValidation.name,
                          enabled: !_busy,
                        ),
                        const SizedBox(height: AppTokens.space12),
                      ],
                      _AuthField(
                        label: AppStrings.email,
                        controller: _email,
                        autofill: AutofillHints.email,
                        keyboard: TextInputType.emailAddress,
                        validator: AuthValidation.email,
                        enabled: !_busy,
                      ),
                      if (!_reset) ...[
                        const SizedBox(height: AppTokens.space16),
                        _AuthField(
                          label: AppStrings.password,
                          controller: _password,
                          password: true,
                          hasSignInError: _admin && _error != null,
                          autofill: _register
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                          validator: _register
                              ? AuthValidation.newPassword
                              : AuthValidation.password,
                          help: _register ? AppStrings.passwordRule : null,
                          enabled: !_busy,
                        ),
                      ],
                      if (_register) ...[
                        const SizedBox(height: AppTokens.space12),
                        _AuthField(
                          label: AppStrings.confirmPassword,
                          controller: _confirmation,
                          password: true,
                          enabled: !_busy,
                          validator: (value) => value == _password.text
                              ? null
                              : AppStrings.passwordMismatch,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (_error != null) _ErrorText(_error!),
              if (_admin) const SizedBox(height: AppTokens.space16),
              if (_login || _admin)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    style: _admin ? _authLinkStyle : null,
                    onPressed: _busy
                        ? null
                        : () => context.push(
                            _admin ? '/forgot?from=admin' : '/forgot',
                          ),
                    child: const Text(AppStrings.forgotPassword),
                  ),
                ),
              SizedBox(
                height: _reset || _admin
                    ? AppTokens.space16
                    : AppTokens.space24,
              ),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy
                      ? (_admin
                            ? AppStrings.adminSignInChecking
                            : AppStrings.working)
                      : _register
                      ? AppStrings.createAccount
                      : _reset
                      ? AppStrings.sendLink
                      : AppStrings.signIn,
                ),
              ),
              if (_login) ...[
                const SizedBox(height: AppTokens.space12),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.space12,
                      ),
                      child: Text(
                        AppStrings.or,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: AppTokens.space12),
                _GoogleSignInButton(
                  onPressed: _busy
                      ? null
                      : () => _perform(actions.signInWithGoogle),
                ),
              ],
              if (_register) ...[
                const SizedBox(height: AppTokens.space24),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(AppStrings.hasAccount),
                    TextButton(
                      onPressed: _busy ? null : () => context.go('/login'),
                      child: const Text(AppStrings.signIn),
                    ),
                  ],
                ),
              ],
            ],
    );
    return _admin ? PopScope(canPop: !_busy, child: layout) : layout;
  }
}

final _authLinkStyle = TextButton.styleFrom(
  minimumSize: const Size(0, AppTokens.tapTarget),
  padding: const EdgeInsets.symmetric(horizontal: AppTokens.space24),
);

class _AuthField extends StatefulWidget {
  const _AuthField({
    required this.label,
    required this.controller,
    required this.enabled,
    this.password = false,
    this.hasSignInError = false,
    this.autofill,
    this.validator,
    this.keyboard,
    this.help,
  });
  final String label;
  final TextEditingController controller;
  final bool enabled, password, hasSignInError;
  final String? autofill, help;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboard;

  @override
  State<_AuthField> createState() => _AuthFieldState();
}

class _AuthFieldState extends State<_AuthField> {
  bool _show = false;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      borderSide: BorderSide.none,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.label, style: theme.textTheme.labelLarge),
        const SizedBox(height: AppTokens.space8),
        TextFormField(
          controller: widget.controller,
          enabled: widget.enabled,
          obscureText: widget.password && !_show,
          keyboardType: widget.keyboard,
          validator: widget.validator,
          autofillHints: [?widget.autofill],
          decoration: InputDecoration(
            filled: true,
            fillColor: scheme.surfaceContainerHighest,
            hintText: widget.password ? null : widget.label,
            border: border,
            enabledBorder: widget.hasSignInError
                ? border.copyWith(borderSide: BorderSide(color: scheme.error))
                : null,
            focusedBorder: border.copyWith(
              borderSide: BorderSide(color: scheme.primary),
            ),
            errorBorder: border.copyWith(
              borderSide: BorderSide(color: scheme.error),
            ),
            focusedErrorBorder: border.copyWith(
              borderSide: BorderSide(color: scheme.error),
            ),
            suffixIcon: widget.password
                ? IconButton(
                    tooltip: _show
                        ? AppStrings.hidePassword
                        : AppStrings.showPassword,
                    onPressed: widget.enabled
                        ? () => setState(() => _show = !_show)
                        : null,
                    icon: Icon(
                      _show ? Symbols.visibility_off : Symbols.visibility,
                    ),
                  )
                : null,
          ),
        ),
        if (widget.help case final help?) ...[
          const SizedBox(height: AppTokens.space8),
          Text(help, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}

class LockedAccountScreen extends ConsumerWidget {
  const LockedAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final profile = ref.watch(currentUserProvider).value;
    final signOut = ref.read(authActionsProvider).signOut;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await signOut();
      },
      child: _AuthLayout(
        center: true,
        children: [
          _StatusIcon(
            icon: Symbols.lock,
            color: theme.colorScheme.error,
            background: theme.brightness == Brightness.light
                ? AppTokens.nfcDangerSoft
                : colors.errorContainer,
          ),
          const SizedBox(height: AppTokens.space16),
          Text(
            AppStrings.lockedTitle,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              height: 26 / 19,
            ),
          ),
          if (profile != null) ...[
            const SizedBox(height: AppTokens.space12),
            Text(
              profile.email,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppTokens.space12),
          Card(
            margin: EdgeInsets.zero,
            color: colors.surface,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
              side: BorderSide(color: colors.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppTokens.space16,
                vertical: AppTokens.space12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(AppStrings.lockReason, style: theme.textTheme.bodySmall),
                  const SizedBox(height: AppTokens.space4),
                  Text(
                    profile?.statusReason ?? AppStrings.demoLockReason,
                    style: theme.textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space12),
          Text(
            AppStrings.lockedHelp,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppTokens.space32),
          FilledButton.icon(
            onPressed: signOut,
            icon: const Icon(Symbols.logout),
            label: const Text(AppStrings.signOut),
          ),
          const SizedBox(height: AppTokens.space12),
          TextButton.icon(
            style: TextButton.styleFrom(
              minimumSize: const Size(0, AppTokens.tapTarget),
            ),
            onPressed: () async {
              await Clipboard.setData(
                const ClipboardData(text: AppStrings.adminEmail),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text(AppStrings.emailCopied)),
                );
              }
            },
            icon: const Icon(Symbols.content_copy),
            label: const Text(AppStrings.copyAdminEmail),
          ),
          const SizedBox(height: AppTokens.space48),
        ],
      ),
    );
  }
}

class AuthLoadingScreen extends ConsumerWidget {
  const AuthLoadingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocked = ref.watch(appAccessProvider) == AppAccess.unavailable;
    if (!blocked &&
        (ref.watch(authStateProvider).isLoading ||
            ref.watch(currentUserProvider).isLoading)) {
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      return _AuthLayout(
        center: true,
        children: [
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .5, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 450),
              builder: (_, opacity, child) =>
                  Opacity(opacity: opacity, child: child),
              child: SizedBox.square(
                dimension: AppTokens.authSplashRingSize,
                child: SvgPicture.asset(
                  'assets/figma/splash-ring.svg',
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppTokens.space20),
          Text(
            AppStrings.appName,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              fontFamily: 'Literata',
              fontSize: AppTokens.authSplashTitleSize,
              height: 38 / 30,
              fontWeight: FontWeight.w600,
              color: colors.primary,
            ),
          ),
          const SizedBox(height: AppTokens.space20),
          Text(
            AppStrings.tagline,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      );
    }
    return _AuthLayout(
      center: true,
      children: [
        const Text(AppStrings.appName),
        const SizedBox(height: AppTokens.space16),
        const Text(AppStrings.profilePending, textAlign: TextAlign.center),
        const SizedBox(height: AppTokens.space16),
        FilledButton(
          onPressed: () async {
            try {
              await ref.read(authActionsProvider).recoverProfile();
            } on AppException catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(error.message)));
              }
            }
          },
          child: const Text(AppStrings.retry),
        ),
        TextButton(
          onPressed: ref.read(authActionsProvider).signOut,
          child: const Text(AppStrings.signOut),
        ),
      ],
    );
  }
}

class _StatusIcon extends StatelessWidget {
  const _StatusIcon({
    required this.icon,
    required this.color,
    required this.background,
  });
  final IconData icon;
  final Color color, background;
  @override
  Widget build(BuildContext context) => Center(
    child: CircleAvatar(
      radius: AppTokens.authStatusIconRadius,
      backgroundColor: background,
      child: Icon(icon, size: AppTokens.space32, color: color),
    ),
  );
}

class _AuthLayout extends StatelessWidget {
  const _AuthLayout({
    required this.children,
    this.title,
    this.center = false,
    this.footer,
  });
  final List<Widget> children;
  final Widget? footer;
  final String? title;
  final bool center;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: title == null ? null : AppBar(title: Text(title!)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final padding = center ? AppTokens.space32 : AppTokens.space24;
            final bottom = footer == null
                ? AppTokens.space12
                : AppTokens.space8;
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                padding,
                AppTokens.space12,
                padding,
                bottom,
              ),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 420,
                    minHeight:
                        (constraints.maxHeight - AppTokens.space12 - bottom)
                            .clamp(0.0, double.infinity),
                  ),
                  child: Column(
                    mainAxisAlignment: center
                        ? MainAxisAlignment.center
                        : MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                      if (footer != null) ...[
                        const SizedBox(height: AppTokens.space16),
                        footer!,
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class PreviewRolesScreen extends ConsumerWidget {
  const PreviewRolesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.read(previewSessionProvider.notifier);
    return _AuthLayout(
      title: AppStrings.demoTitle,
      children: [
        const Text(AppStrings.demoDescription),
        const SizedBox(height: AppTokens.space16),
        FilledButton(
          onPressed: () => session.select(PreviewSession.reader),
          child: const Text(AppStrings.continueAsReader),
        ),
        OutlinedButton(
          onPressed: () => session.select(PreviewSession.admin),
          child: const Text(AppStrings.continueAsAdmin),
        ),
        TextButton(
          onPressed: () => session.select(PreviewSession.locked),
          child: const Text(AppStrings.previewLocked),
        ),
      ],
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppTokens.space8),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}

class _GoogleSignInButton extends StatelessWidget {
  const _GoogleSignInButton({required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: dark ? AppTokens.googleDarkSurface : AppTokens.surface,
        foregroundColor: dark
            ? AppTokens.googleDarkText
            : AppTokens.googleLightText,
        side: BorderSide(
          color: dark
              ? AppTokens.googleDarkBorder
              : AppTokens.googleLightBorder,
        ),
        shape: const StadiumBorder(),
        textStyle: AppTokens.googleButtonText,
        minimumSize: const Size.fromHeight(AppTokens.tapTarget),
        padding: const EdgeInsets.symmetric(horizontal: 12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/brand/google-g.png',
            width: 20,
            height: 20,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 10),
          const Flexible(child: Text(AppStrings.signInGoogle)),
        ],
      ),
    );
  }
}

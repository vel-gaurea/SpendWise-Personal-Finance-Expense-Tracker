import 'dart:async';

import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/utils/app_validators.dart';
import 'auth_providers.dart';
import 'widgets/login_mascot.dart';

/// Clean sign-in screen matching the animated Rive bear reference layout.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  static const List<String> _highlights = [
    'Track every rupee effortlessly',
    'Smart monthly budgets',
    'Clear spending insights',
  ];

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  MascotMood _mood = MascotMood.neutral;
  int _reactionTick = 0;
  int _shakeTick = 0;
  int _highlightIndex = 0;
  Timer? _highlightTimer;

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(_onFocusChange);
    _passwordFocus.addListener(_onFocusChange);
    _highlightTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (mounted) {
        setState(() {
          _highlightIndex = (_highlightIndex + 1) % _highlights.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _emailFocus.removeListener(_onFocusChange);
    _passwordFocus.removeListener(_onFocusChange);
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  void _triggerMood(MascotMood mood) {
    if (!mounted) return;
    setState(() {
      _mood = mood;
      _reactionTick++;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _shakeTick++);
      _triggerMood(MascotMood.sad);
      return;
    }

    _emailFocus.unfocus();
    _passwordFocus.unfocus();

    setState(() {
      _isSubmitting = true;
      _mood = MascotMood.neutral;
    });

    try {
      await ref
          .read(authSessionProvider.notifier)
          .login(
            email: _emailController.text,
            password: _passwordController.text,
          );
      if (mounted) {
        _triggerMood(MascotMood.happy);
      }
    } on ApiException catch (e) {
      _triggerMood(MascotMood.sad);
      _showError(e.message);
    } catch (e) {
      _triggerMood(MascotMood.sad);
      _showError('Sign in failed: $e');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);
    final emailLength = _emailController.text.length;
    final lookProgress = (emailLength / 26.0).clamp(0.0, 1.0);

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Center(
                        child: Text(
                          'Welcome to SpendWise',
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      )
                      .animate()
                      .fadeIn(duration: 260.ms)
                      .slideY(begin: -0.08, end: 0, curve: Curves.easeOutCubic)
                      .shimmer(delay: 250.ms, duration: 900.ms),
                  const SizedBox(height: 6),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer
                            .withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        child: Text(
                          _highlights[_highlightIndex],
                          key: ValueKey(_highlightIndex),
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onPrimaryContainer,
                              ),
                        ),
                      ),
                    ),
                  ).animate(delay: 80.ms).fadeIn(duration: 240.ms),
                  LoginMascot(
                    isLooking: _emailFocus.hasFocus,
                    isHandsUp: _passwordFocus.hasFocus && _obscurePassword,
                    lookProgress: lookProgress,
                    mood: _mood,
                    reactionTick: _reactionTick,
                  ),
                  if (session.message != null) ...[
                    const SizedBox(height: 12),
                    Card(
                      color: Theme.of(context).colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          session.message!,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextFormField(
                        controller: _emailController,
                        focusNode: _emailFocus,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                        ),
                        onChanged: (_) =>
                            setState(() => _mood = MascotMood.neutral),
                        onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                        validator: AppValidators.email,
                      )
                      .animate(target: _shakeTick.isOdd ? 1 : 0)
                      .shakeX(hz: 5, amount: 4, duration: 280.ms),
                  const SizedBox(height: 18),
                  TextFormField(
                        controller: _passwordController,
                        focusNode: _passwordFocus,
                        obscureText: _obscurePassword,
                        textInputAction: TextInputAction.done,
                        autofillHints: const [AutofillHints.password],
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                          suffixIcon: IconButton(
                            tooltip: _obscurePassword
                                ? 'Show password'
                                : 'Hide password',
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () {
                              setState(
                                () => _obscurePassword = !_obscurePassword,
                              );
                            },
                          ),
                        ),
                        onChanged: (_) =>
                            setState(() => _mood = MascotMood.neutral),
                        onFieldSubmitted: (_) =>
                            _isSubmitting ? null : _submit(),
                        validator: (value) {
                          if ((value ?? '').isEmpty) {
                            return 'Password is required.';
                          }
                          return null;
                        },
                      )
                      .animate(target: _shakeTick.isOdd ? 1 : 0)
                      .shakeX(hz: 5, amount: 4, duration: 280.ms),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => context.push(AppRoutes.forgotPassword),
                      child: const Text('Forgot password?'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: TextButton(
                      onPressed: () =>
                          context.pushReplacement(AppRoutes.register),
                      child: const Text('Not having account? Sign up!'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: SizedBox(
                      width: 240,
                      height: 50,
                      child: FilledButton(
                        onPressed: _isSubmitting ? null : _submit,
                        child: Text(
                          _isSubmitting ? 'Signing in...' : 'Sign In',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/network/api_exceptions.dart';
import '../../../core/utils/app_validators.dart';
import '../../../core/widgets/spendwise_logo.dart';
import 'auth_providers.dart';
import 'widgets/login_mascot.dart';

/// Registration screen for creating a SpendWise cloud-synced account.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  MascotMood _mood = MascotMood.neutral;
  int _reactionTick = 0;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(_onFocusChange);
    _emailFocus.addListener(_onFocusChange);
    _passwordFocus.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _nameFocus.removeListener(_onFocusChange);
    _emailFocus.removeListener(_onFocusChange);
    _passwordFocus.removeListener(_onFocusChange);
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _nameController.dispose();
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
      _triggerMood(MascotMood.sad);
      return;
    }

    _nameFocus.unfocus();
    _emailFocus.unfocus();
    _passwordFocus.unfocus();

    setState(() {
      _isSubmitting = true;
      _mood = MascotMood.neutral;
    });

    try {
      await ref
          .read(authSessionProvider.notifier)
          .register(
            email: _emailController.text,
            displayName: _nameController.text,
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
      _showError('Registration failed: $e');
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
    final activeTextLength = _emailFocus.hasFocus
        ? _emailController.text.length
        : _nameController.text.length;
    final lookProgress = (activeTextLength / 26.0).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpendWiseLogo(size: 26),
            SizedBox(width: 10),
            Text('Create Account'),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              children: [
                Center(
                  child: LoginMascot(
                    isLooking: _nameFocus.hasFocus || _emailFocus.hasFocus,
                    isHandsUp: _passwordFocus.hasFocus && _obscurePassword,
                    lookProgress: lookProgress,
                    mood: _mood,
                    reactionTick: _reactionTick,
                    height: 210,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Create your account',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nameController,
                  focusNode: _nameFocus,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Display Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  onChanged: (_) => setState(() => _mood = MascotMood.neutral),
                  onFieldSubmitted: (_) => _emailFocus.requestFocus(),
                  validator: (value) {
                    if ((value?.trim().length ?? 0) < 2) {
                      return 'Enter at least 2 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _emailController,
                  focusNode: _emailFocus,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  onChanged: (_) => setState(() => _mood = MascotMood.neutral),
                  onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                  validator: AppValidators.email,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _passwordController,
                  focusNode: _passwordFocus,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    helperText: 'At least 8 characters',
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
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                    ),
                  ),
                  onChanged: (_) => setState(() => _mood = MascotMood.neutral),
                  onFieldSubmitted: (_) => _isSubmitting ? null : _submit(),
                  validator: (value) {
                    if ((value ?? '').length < 8) {
                      return 'Password must be at least 8 characters.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _isSubmitting ? 'Creating account...' : 'Create Account',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.pushReplacement(AppRoutes.login),
                  child: const Text('Already have an account? Sign in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

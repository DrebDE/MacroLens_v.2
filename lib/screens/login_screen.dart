import 'package:flutter/material.dart';

import '../models/legal_section.dart';
import '../theme/app_colors.dart';
import '../utils/validators.dart';
import '../widgets/auth_widgets.dart';
import 'forgot_password_screen.dart';
import 'legal_screen.dart';

/// Device-local demo Sign In and Create Account screen.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onContinue});

  final Future<void> Function(String? displayName) onContinue;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  bool accepted = false;
  bool register = false;
  bool showPassword = false;
  bool submitting = false;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> enterDemo() async {
    if (submitting) return;
    if (register && !accepted) return;
    if (!(formKey.currentState?.validate() ?? false)) return;
    // Never retain or store the entered password.
    password.clear();
    setState(() => submitting = true);
    try {
      await widget.onContinue(register ? name.text.trim() : null);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save this device’s sign-in. Try again.'),
        ),
      );
      setState(() => submitting = false);
    }
  }

  Future<void> openForgotPassword() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ForgotPasswordScreen(initialEmail: email.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Form(
                  key: formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: AppColors.green,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: const Icon(
                              Icons.center_focus_strong_rounded,
                              color: Colors.white,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'MacroLens',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      Text(
                        register ? 'START YOUR JOURNEY' : 'WELCOME BACK',
                        style: const TextStyle(
                          color: AppColors.green,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        register
                            ? 'Create your account'
                            : 'Sign in to MacroLens',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        register
                            ? 'Set up your profile and get a personalized daily goal.'
                            : 'Continue tracking your meals and daily progress.',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      AuthTabs(
                        register: register,
                        onChanged: (value) => setState(() {
                          register = value;
                          if (!register) accepted = false;
                        }),
                      ),
                      const SizedBox(height: 18),
                      AnimatedSize(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: register
                            ? Column(
                                children: [
                                  TextFormField(
                                    controller: name,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    maxLength: 60,
                                    decoration: const InputDecoration(
                                      labelText: 'Full name',
                                      hintText: 'Alex Smith',
                                      counterText: '',
                                      prefixIcon: Icon(Icons.person_outline),
                                    ),
                                    validator: (value) =>
                                        (value ?? '').trim().isEmpty
                                            ? 'Enter your full name.'
                                            : null,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                      TextFormField(
                        controller: email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(
                          labelText: 'Email address',
                          hintText: 'you@example.com',
                          prefixIcon: Icon(Icons.mail_outline_rounded),
                        ),
                        validator: (value) => isValidEmail(value ?? '')
                            ? null
                            : 'Enter a valid email address.',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: password,
                        obscureText: !showPassword,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => enterDemo(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          hintText: 'At least 8 characters',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip: showPassword
                                ? 'Hide password'
                                : 'Show password',
                            onPressed: () =>
                                setState(() => showPassword = !showPassword),
                            icon: Icon(
                              showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        validator: (value) {
                          final v = value ?? '';
                          if (v.length < 8) return 'Use at least 8 characters.';
                          if (v.length > 128) {
                            return 'Use 128 characters or fewer.';
                          }
                          return null;
                        },
                      ),
                      if (!register)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: openForgotPassword,
                            child: const Text('Forgot password?'),
                          ),
                        ),
                      if (register) ...[
                        const SizedBox(height: 6),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: accepted,
                          onChanged: (value) =>
                              setState(() => accepted = value ?? false),
                          title: AgreementText(
                            onTerms: () => showLegal(context, LegalKind.terms),
                            onPrivacy: () =>
                                showLegal(context, LegalKind.privacy),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: submitting || (register && !accepted)
                              ? null
                              : enterDemo,
                          child: submitting
                              ? const SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  register ? 'Create my account' : 'Sign in',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => setState(() {
                          register = !register;
                          if (!register) accepted = false;
                        }),
                        child: Text(
                          register
                              ? 'Already have an account? Sign in'
                              : 'New to MacroLens? Create an account',
                        ),
                      ),
                      if (!register) ...[
                        const SizedBox(height: 2),
                        LegalFooter(
                          onTerms: () => showLegal(context, LegalKind.terms),
                          onPrivacy: () =>
                              showLegal(context, LegalKind.privacy),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: AppColors.lime.withValues(alpha: .65),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Text(
                          'Local demo sign-in: credentials are validated on this device only and are never sent or stored. This phone remembers that you signed in until you sign out.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.muted,
                            fontSize: 11,
                            height: 1.4,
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
      );
}

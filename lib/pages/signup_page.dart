import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../state/app_state.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();

  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _hidePassword = true;
  bool _hideConfirmPassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate() || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      await AuthService.instance.register(
        username: _usernameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created! Please verify your email before logging in.',
          ),
        ),
      );

      AppRouter.instance.go(KPage.verification);
    } on FirebaseAuthException {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'We could not complete registration. Please check your details and try again.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Something went wrong. Please try again later.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    required Color headingColor,
    required Color accent,
    required Color borderColor,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: headingColor.withValues(alpha: 0.48),
        fontSize: 14,
      ),
      prefixIcon: Icon(
        icon,
        color: accent,
        size: 21,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: headingColor.withValues(alpha: 0.035),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: accent,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: Colors.redAccent,
          width: 1.5,
        ),
      ),
    );
  }

  Widget _buildField({
    required String label,
    required String hint,
    required IconData icon,
    required TextEditingController controller,
    required Color headingColor,
    required Color accent,
    required Color borderColor,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    bool obscureText = false,
    Widget? suffix,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: headingColor,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 5),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          obscureText: obscureText,
          autocorrect: false,
          enabled: !_isLoading,
          style: TextStyle(
            color: headingColor,
            fontSize: 14,
          ),
          decoration: _inputDecoration(
            hint: hint,
            icon: icon,
            headingColor: headingColor,
            accent: accent,
            borderColor: borderColor,
            suffix: suffix,
          ),
          validator: validator,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final backgroundColor =
        isDark ? const Color(0xFF102B36) : const Color(0xFFF7F6EF);
    final accent = isDark ? const Color(0xFF9DDCC5) : const Color(0xFF668B70);
    final headingColor =
        isDark ? const Color(0xFFF1F5EF) : const Color(0xFF243C38);
    final secondaryColor =
        isDark ? const Color(0xFFB5C9C0) : const Color(0xFF71817A);
    final borderColor =
        isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFDCE5DB);
    final buttonTextColor = isDark ? const Color(0xFF102B36) : Colors.white;

    return Scaffold(
      backgroundColor: backgroundColor,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              isDark
                  ? 'assets/images/kalma_dark_bg.png'
                  : 'assets/images/kalma_light_bg.png',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => ColoredBox(color: backgroundColor),
            ),
          ),
          Positioned.fill(
            child: ColoredBox(
              color: backgroundColor.withValues(alpha: 0.55),
            ),
          ),
          Positioned(
            top: -90,
            right: -75,
            child: Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.09),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -85,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withValues(alpha: 0.08),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final keyboardOpen =
                    MediaQuery.of(context).viewInsets.bottom > 0;
                final compact = constraints.maxHeight < 720 || keyboardOpen;
                final veryCompact = constraints.maxHeight < 570;

                final contentWidth =
                    constraints.maxWidth > 420 ? 420.0 : constraints.maxWidth;

                final fieldGap = compact ? 7.0 : 9.0;

                return Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: constraints.maxWidth < 360 ? 22 : 28,
                      vertical: compact ? 4 : 14,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: contentWidth,
                        child: Form(
                          key: _formKey,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(
                                child: Image.asset(
                                  'assets/images/kalma_logo.png',
                                  width: compact ? 62 : 82,
                                  height: compact ? 62 : 82,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, __, ___) => Icon(
                                    Icons.favorite_rounded,
                                    size: compact ? 55 : 72,
                                    color: accent,
                                  ),
                                ),
                              ),
                              SizedBox(height: compact ? 8 : 15),
                              Text(
                                'YOUR SPACE TO GROW',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 2.2,
                                ),
                              ),
                              SizedBox(height: compact ? 8 : 13),
                              Text(
                                "Let's begin together.",
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: headingColor,
                                  fontSize: compact ? 27 : 32,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -1,
                                ),
                              ),
                              const SizedBox(height: 7),
                              Text(
                                'Create your personal space for well-being.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: secondaryColor,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                              SizedBox(height: compact ? 15 : 22),
                              _buildField(
                                label: 'Username',
                                hint: 'Choose a username',
                                icon: Icons.person_outline_rounded,
                                controller: _usernameController,
                                headingColor: headingColor,
                                accent: accent,
                                borderColor: borderColor,
                                textInputAction: TextInputAction.next,
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter a username.';
                                  }
                                  if (value.trim().length < 3) {
                                    return 'Username must be at least 3 characters.';
                                  }
                                  return null;
                                },
                              ),
                              SizedBox(height: fieldGap),
                              _buildField(
                                label: 'Email Address',
                                hint: 'Enter your email',
                                icon: Icons.mail_outline_rounded,
                                controller: _emailController,
                                headingColor: headingColor,
                                accent: accent,
                                borderColor: borderColor,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                validator: (value) {
                                  final email = value?.trim() ?? '';
                                  if (email.isEmpty) {
                                    return 'Please enter your email.';
                                  }
                                  if (!RegExp(
                                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                  ).hasMatch(email)) {
                                    return 'Please enter a valid email.';
                                  }
                                  return null;
                                },
                              ),
                              SizedBox(height: fieldGap),
                              _buildField(
                                label: 'Password',
                                hint: 'Create a password',
                                icon: Icons.lock_outline_rounded,
                                controller: _passwordController,
                                headingColor: headingColor,
                                accent: accent,
                                borderColor: borderColor,
                                obscureText: _hidePassword,
                                textInputAction: TextInputAction.next,
                                suffix: IconButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () {
                                          setState(() {
                                            _hidePassword = !_hidePassword;
                                          });
                                        },
                                  icon: Icon(
                                    _hidePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: secondaryColor,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter a password.';
                                  }
                                  if (value.length < 8) {
                                    return 'Password must be at least 8 characters.';
                                  }
                                  return null;
                                },
                              ),
                              SizedBox(height: fieldGap),
                              _buildField(
                                label: 'Confirm Password',
                                hint: 'Re-enter your password',
                                icon: Icons.lock_outline_rounded,
                                controller: _confirmPasswordController,
                                headingColor: headingColor,
                                accent: accent,
                                borderColor: borderColor,
                                obscureText: _hideConfirmPassword,
                                textInputAction: TextInputAction.done,
                                suffix: IconButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () {
                                          setState(() {
                                            _hideConfirmPassword =
                                                !_hideConfirmPassword;
                                          });
                                        },
                                  icon: Icon(
                                    _hideConfirmPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: secondaryColor,
                                    size: 20,
                                  ),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please confirm your password.';
                                  }
                                  if (value != _passwordController.text) {
                                    return 'Passwords do not match.';
                                  }
                                  return null;
                                },
                              ),
                              SizedBox(height: compact ? 13 : 18),
                              SizedBox(
                                height: 53,
                                child: FilledButton(
                                  onPressed: _isLoading ? null : _register,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: buttonTextColor,
                                    disabledBackgroundColor:
                                        accent.withValues(alpha: 0.5),
                                    elevation: 2,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                    ),
                                  ),
                                  child: _isLoading
                                      ? SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: buttonTextColor,
                                          ),
                                        )
                                      : const Text(
                                          'Create Account',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                ),
                              ),
                              SizedBox(height: compact ? 9 : 15),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Already have an account?',
                                    style: TextStyle(
                                      color: secondaryColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () {
                                            AppRouter.instance.go(
                                              KPage.login,
                                            );
                                          },
                                    style: TextButton.styleFrom(
                                      foregroundColor: accent,
                                      padding: const EdgeInsets.only(
                                        left: 4,
                                        right: 0,
                                      ),
                                      minimumSize: const Size(0, 36),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: Text(
                                      'Log In',
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (!veryCompact) ...[
                                const SizedBox(height: 3),
                                Center(
                                  child: Text(
                                    'Take your time. This is your space.',
                                    style: TextStyle(
                                      color: secondaryColor,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

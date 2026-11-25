import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../services/auth_service.dart';
import '../state/app_state.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _hidePassword = true;
  bool _isLoading = false;
  bool _isGoogleLoading = false;

  bool get _isBusy => _isLoading || _isGoogleLoading;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate() || _isBusy) return;

    setState(() => _isLoading = true);

    try {
      final credential = await AuthService.instance.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      final user = credential.user;

      if (user == null) {
        _showMessage('Unable to log in. Please try again.');
        return;
      }

      if (!user.emailVerified) {
        if (!mounted) return;
        AppRouter.instance.go(KPage.verification);
        return;
      }

      if (!mounted) return;
      AppRouter.instance.go(KPage.home);
    } on FirebaseAuthException catch (e) {
      debugPrint('Email login Firebase error: ${e.code}');
      debugPrint('Message: ${e.message}');
      _showMessage(
        'Unable to log in. Please check your email and password.',
      );
    } catch (e, stackTrace) {
      debugPrint('Email login error: $e');
      debugPrintStack(stackTrace: stackTrace);
      _showMessage('Unable to log in. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_isBusy) return;

    setState(() => _isGoogleLoading = true);

    try {
      final credential = await AuthService.instance.signInWithGoogle();

      final user = credential.user;

      if (user == null) {
        _showMessage('Google sign-in returned no user.');
        return;
      }

      if (!user.emailVerified) {
        if (!mounted) return;
        AppRouter.instance.go(KPage.verification);
        return;
      }

      if (!mounted) return;
      AppRouter.instance.go(KPage.home);
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Google Sign-In error: ${e.code}');
      debugPrint('Firebase message: ${e.message}');
      _showMessage('Firebase error: ${e.code}');
    } on GoogleSignInException catch (e) {
      debugPrint('Google Sign-In error: ${e.code}');
      debugPrint('Google description: ${e.description}');
      _showMessage('Google error: ${e.code}');
    } catch (e, stackTrace) {
      debugPrint('Unexpected Google Sign-In error: $e');
      debugPrintStack(stackTrace: stackTrace);
      _showMessage('Google error: $e');
    } finally {
      if (mounted) {
        setState(() => _isGoogleLoading = false);
      }
    }
  }

  void _forgotPassword() {
    if (_isBusy) return;
    AppRouter.instance.go(KPage.forgotPassword);
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    required Color accent,
    required Color textColor,
    required Color borderColor,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: textColor.withValues(alpha: 0.48),
        fontSize: 14,
      ),
      prefixIcon: Icon(icon, color: accent, size: 21),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: textColor.withValues(alpha: 0.035),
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
        borderSide: BorderSide(color: accent, width: 1.5),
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

    final backgroundImage = isDark
        ? 'assets/images/kalma_dark_bg.png'
        : 'assets/images/kalma_light_bg.png';

    return Scaffold(
      backgroundColor: backgroundColor,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              backgroundImage,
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
          Positioned(
            top: 95,
            right: 28,
            child: Icon(
              Icons.eco_rounded,
              size: 38,
              color: accent.withValues(alpha: 0.22),
            ),
          ),
          Positioned(
            bottom: 100,
            left: 24,
            child: Icon(
              Icons.spa_rounded,
              size: 32,
              color: accent.withValues(alpha: 0.20),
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
                                'YOUR SPACE TO BREATHE',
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
                                'Welcome back.',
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
                                'Your space to pause and reconnect.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: secondaryColor,
                                  fontSize: 14,
                                  height: 1.5,
                                ),
                              ),
                              SizedBox(height: compact ? 22 : 32),
                              Text(
                                'Email Address',
                                style: TextStyle(
                                  color: headingColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 7),
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                enabled: !_isBusy,
                                style: TextStyle(
                                  color: headingColor,
                                  fontSize: 14,
                                ),
                                decoration: _inputDecoration(
                                  hint: 'Enter your email',
                                  icon: Icons.mail_outline_rounded,
                                  accent: accent,
                                  textColor: headingColor,
                                  borderColor: borderColor,
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter your email.';
                                  }
                                  if (!value.contains('@') ||
                                      !value.contains('.')) {
                                    return 'Please enter a valid email.';
                                  }
                                  return null;
                                },
                              ),
                              SizedBox(height: compact ? 13 : 19),
                              Text(
                                'Password',
                                style: TextStyle(
                                  color: headingColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 7),
                              TextFormField(
                                controller: _passwordController,
                                obscureText: _hidePassword,
                                textInputAction: TextInputAction.done,
                                enabled: !_isBusy,
                                style: TextStyle(
                                  color: headingColor,
                                  fontSize: 14,
                                ),
                                onFieldSubmitted: (_) => _login(),
                                decoration: _inputDecoration(
                                  hint: 'Enter your password',
                                  icon: Icons.lock_outline_rounded,
                                  accent: accent,
                                  textColor: headingColor,
                                  borderColor: borderColor,
                                  suffixIcon: IconButton(
                                    onPressed: _isBusy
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
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your password.';
                                  }
                                  return null;
                                },
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _isBusy ? null : _forgotPassword,
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 5,
                                    ),
                                    minimumSize: const Size(0, 34),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    'Forgot Password?',
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: compact ? 8 : 13),
                              SizedBox(
                                height: 53,
                                child: FilledButton(
                                  onPressed: _isBusy ? null : _login,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: accent,
                                    foregroundColor: isDark
                                        ? const Color(0xFF102B36)
                                        : Colors.white,
                                    elevation: 2,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                    ),
                                  ),
                                  child: _isLoading
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Text(
                                          'Log In',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                ),
                              ),
                              SizedBox(height: compact ? 15 : 22),
                              Row(
                                children: [
                                  Expanded(
                                    child: Divider(color: borderColor),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    child: Text(
                                      'OR CONTINUE WITH',
                                      style: TextStyle(
                                        color: secondaryColor,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.3,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Divider(color: borderColor),
                                  ),
                                ],
                              ),
                              SizedBox(height: compact ? 14 : 20),
                              SizedBox(
                                height: 51,
                                child: OutlinedButton.icon(
                                  onPressed: _isBusy ? null : _signInWithGoogle,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: headingColor,
                                    side: BorderSide(color: borderColor),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(17),
                                    ),
                                  ),
                                  icon: _isGoogleLoading
                                      ? const SizedBox(
                                          width: 19,
                                          height: 19,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.g_mobiledata_rounded,
                                          size: 29,
                                        ),
                                  label: const Text(
                                    'Continue with Google',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: compact ? 15 : 22),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'New to KALMA?',
                                    style: TextStyle(
                                      color: secondaryColor,
                                      fontSize: 13,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _isBusy
                                        ? null
                                        : () {
                                            AppRouter.instance.go(
                                              KPage.signup,
                                            );
                                          },
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.only(
                                        left: 4,
                                        right: 0,
                                      ),
                                      minimumSize: const Size(0, 36),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: Text(
                                      'Create an account',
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
                                  child: TextButton(
                                    onPressed: _isBusy
                                        ? null
                                        : () {
                                            AppRouter.instance.go(
                                              KPage.welcome,
                                            );
                                          },
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      minimumSize: const Size(0, 32),
                                    ),
                                    child: Text(
                                      'Back to Welcome',
                                      style: TextStyle(
                                        color: secondaryColor,
                                        fontSize: 11,
                                      ),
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

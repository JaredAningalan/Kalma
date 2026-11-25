import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../state/app_state.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  bool _isLoading = false;
  bool _emailSent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendResetEmail() async {
    if (!_formKey.currentState!.validate() || _isLoading) return;

    setState(() => _isLoading = true);

    try {
      await AuthService.instance.resetPassword(
        _emailController.text.trim(),
      );

      if (!mounted) return;

      setState(() {
        _emailSent = true;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'We could not process your request. Please try again.',
          ),
        ),
      );
    }
  }

  InputDecoration _inputDecoration({
    required Color headingColor,
    required Color accent,
    required Color borderColor,
  }) {
    return InputDecoration(
      hintText: 'Enter your email',
      hintStyle: TextStyle(
        color: headingColor.withValues(alpha: 0.48),
        fontSize: 14,
      ),
      prefixIcon: Icon(
        Icons.mail_outline_rounded,
        color: accent,
        size: 21,
      ),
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

                return Stack(
                  children: [
                    Positioned(
                      top: 4,
                      left: 4,
                      child: IconButton(
                        onPressed: _isLoading
                            ? null
                            : () {
                                AppRouter.instance.go(KPage.login);
                              },
                        icon: Icon(
                          Icons.arrow_back_rounded,
                          color: headingColor,
                        ),
                        tooltip: 'Back to Login',
                      ),
                    ),
                    Center(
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
                                    _emailSent
                                        ? 'A LITTLE STEP FORWARD'
                                        : 'YOUR SPACE TO RESET',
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
                                    _emailSent
                                        ? 'Check your inbox.'
                                        : 'A fresh start begins here.',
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
                                    _emailSent
                                        ? 'If an account matches that email address, you will receive instructions to reset your password. Please check your inbox and spam folder.'
                                        : 'It happens. Enter the email address linked to your KALMA account, and we will send you instructions to reset your password.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: secondaryColor,
                                      fontSize: 14,
                                      height: 1.5,
                                    ),
                                  ),
                                  SizedBox(
                                    height: compact ? 20 : 28,
                                  ),
                                  if (!_emailSent) ...[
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
                                      textInputAction: TextInputAction.done,
                                      autofillHints: const [
                                        AutofillHints.email,
                                      ],
                                      autocorrect: false,
                                      enabled: !_isLoading,
                                      style: TextStyle(
                                        color: headingColor,
                                        fontSize: 14,
                                      ),
                                      decoration: _inputDecoration(
                                        headingColor: headingColor,
                                        accent: accent,
                                        borderColor: borderColor,
                                      ),
                                      onFieldSubmitted: (_) =>
                                          _sendResetEmail(),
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
                                    SizedBox(
                                      height: compact ? 13 : 19,
                                    ),
                                    SizedBox(
                                      height: 53,
                                      child: FilledButton(
                                        onPressed:
                                            _isLoading ? null : _sendResetEmail,
                                        style: FilledButton.styleFrom(
                                          backgroundColor: accent,
                                          foregroundColor: buttonTextColor,
                                          disabledBackgroundColor:
                                              accent.withValues(
                                            alpha: 0.5,
                                          ),
                                          elevation: 2,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(17),
                                          ),
                                        ),
                                        child: _isLoading
                                            ? SizedBox(
                                                width: 22,
                                                height: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: buttonTextColor,
                                                ),
                                              )
                                            : const Text(
                                                'Send Reset Link',
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: 0.3,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ] else ...[
                                    Center(
                                      child: Container(
                                        width: 76,
                                        height: 76,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: accent.withValues(
                                            alpha: 0.13,
                                          ),
                                        ),
                                        child: Icon(
                                          Icons.mark_email_read_outlined,
                                          size: 39,
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    SizedBox(
                                      height: 53,
                                      child: FilledButton(
                                        onPressed: () {
                                          AppRouter.instance.go(
                                            KPage.login,
                                          );
                                        },
                                        style: FilledButton.styleFrom(
                                          backgroundColor: accent,
                                          foregroundColor: buttonTextColor,
                                          elevation: 2,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(17),
                                          ),
                                        ),
                                        child: const Text(
                                          'Back to Login',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    TextButton(
                                      onPressed: () {
                                        setState(() {
                                          _emailSent = false;
                                        });
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor: accent,
                                        minimumSize: const Size(0, 36),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      child: const Text(
                                        'Try another email',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (!veryCompact) ...[
                                    SizedBox(
                                      height: compact ? 10 : 15,
                                    ),
                                    Center(
                                      child: Text(
                                        'Take a breath. You are right where you need to be.',
                                        textAlign: TextAlign.center,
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
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

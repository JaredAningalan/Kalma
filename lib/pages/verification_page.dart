import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../state/app_state.dart';

class VerificationPage extends StatefulWidget {
  const VerificationPage({super.key});

  @override
  State<VerificationPage> createState() => _VerificationPageState();
}

class _VerificationPageState extends State<VerificationPage> {
  bool _isChecking = false;
  bool _isResending = false;
  String? _message;

  Future<void> _checkVerification() async {
    if (_isChecking || _isResending) return;

    setState(() {
      _isChecking = true;
      _message = null;
    });

    try {
      final isVerified = await AuthService.instance.reloadVerificationStatus();

      if (!mounted) return;

      if (isVerified) {
        await AuthService.instance.logout();

        if (!mounted) return;

        AppRouter.instance.go(KPage.login);
      } else {
        setState(() {
          _message = 'Your email is not verified yet. Please check your inbox.';
        });
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _message = 'Unable to check verification. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isChecking = false);
      }
    }
  }

  Future<void> _resendEmail() async {
    if (_isResending || _isChecking) return;

    setState(() {
      _isResending = true;
      _message = null;
    });

    try {
      await AuthService.instance.resendVerificationEmail();

      if (!mounted) return;

      setState(() {
        _message = 'A new verification email has been sent. '
            'Please check your inbox and spam folder.';
      });
    } on FirebaseAuthException {
      if (!mounted) return;

      setState(() {
        _message = 'We could not send the email right now. '
            'Please wait a moment and try again.';
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _message = 'Something went wrong. Please try again later.';
      });
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  Future<void> _backToLogin() async {
    if (_isChecking || _isResending) return;

    try {
      await AuthService.instance.logout();

      if (!mounted) return;

      AppRouter.instance.go(KPage.login);
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _message = 'Unable to return to Login. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final email = AuthService.instance.currentUser?.email ?? '';
    final isBusy = _isChecking || _isResending;

    return Scaffold(
      backgroundColor: colors.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              isDark
                  ? 'assets/images/kalma_dark_bg.png'
                  : 'assets/images/kalma_light_bg.png',
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const [
                              Color(0xFF102B36),
                              Color(0xFF173E49),
                              Color(0xFF10252F),
                            ]
                          : const [
                              Color(0xFFFFF9EC),
                              Color(0xFFF0F5E9),
                              Color(0xFFE5F2E9),
                            ],
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned.fill(
            child: Container(
              color: colors.surface.withValues(alpha: 0.18),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(26),
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: 0.90),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: colors.outlineVariant.withValues(
                          alpha: 0.45,
                        ),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.06),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: colors.primaryContainer,
                            ),
                            child: Icon(
                              Icons.mark_email_read_outlined,
                              size: 40,
                              color: colors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Verify Your Email',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.onSurface,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'We sent a verification link to:',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          email.isEmpty ? 'Email address unavailable' : email,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Open the email and tap the verification link. '
                          'After verifying, return to Kalma and check your status.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 28),
                        SizedBox(
                          height: 52,
                          child: FilledButton(
                            onPressed: isBusy ? null : _checkVerification,
                            style: FilledButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _isChecking
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'I Have Verified My Email',
                                  ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 50,
                          child: OutlinedButton(
                            onPressed: isBusy ? null : _resendEmail,
                            style: OutlinedButton.styleFrom(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _isResending
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Resend Verification Email',
                                  ),
                          ),
                        ),
                        if (_message != null) ...[
                          const SizedBox(height: 18),
                          Text(
                            _message!,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.primary,
                              height: 1.4,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        TextButton(
                          onPressed: isBusy ? null : _backToLogin,
                          child: const Text('Back to Log In'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

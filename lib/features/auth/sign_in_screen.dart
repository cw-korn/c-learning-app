import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../data/auth_service.dart';
import '../../data/user_repository.dart';
import '../../widgets/chunky.dart';
import '../../widgets/code.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await ref.read(authServiceProvider).signInWithGoogle();
      if (user != null) {
        await UserRepository(
          FirebaseFirestore.instance,
          user.uid,
        ).onSignIn(email: user.email, displayName: user.displayName, photoUrl: user.photoURL);
      }
    } on SignInException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Something went wrong: $e';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset('assets/cats/cat_level_5.png', height: 200)
                      .animate(onPlay: (a) => a.repeat(reverse: true))
                      .moveY(begin: 0, end: -8, duration: 1600.ms, curve: Curves.easeInOut),
                  const SizedBox(height: 16),
                  Text('Learn C,\none bite at a time.', textAlign: TextAlign.center, style: t.headlineMedium),
                  const SizedBox(height: 12),
                  Text(
                    'Short lessons, instant feedback and a streak to keep you coming back.',
                    textAlign: TextAlign.center,
                    style: t.bodyLarge?.copyWith(color: c.muted),
                  ),
                  const SizedBox(height: 24),
                  const CodeWindow(
                    code: '#include <stdio.h>\n\nint main(void) {\n    printf("Hello, C!\\n");\n    return 0;\n}',
                  ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.1, end: 0),
                  const SizedBox(height: 28),
                  if (_error != null) ...[
                    ChunkyCard(
                      color: c.dangerSoft,
                      borderColor: c.danger.withValues(alpha: 0.4),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded, color: c.danger),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(_error!, style: t.bodyMedium?.copyWith(color: c.danger)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (AuthService.googleSupported)
                    ChunkyButton(
                      label: _busy ? 'Signing in…' : 'Continue with Google',
                      icon: Icons.login_rounded,
                      onPressed: _busy ? null : _signIn,
                    )
                  else
                    Text(
                      'Sign-in on this platform is coming soon. Use the web, Android, iOS or macOS app for now.',
                      textAlign: TextAlign.center,
                      style: t.bodyMedium?.copyWith(color: c.muted),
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

import 'dart:ui';
import 'package:flutter/material.dart';

import 'auth_service.dart';

class LoginPage extends StatefulWidget {
  final VoidCallback? onSignUp;
  final Future<void> Function()? onGoogleSignIn;

  const LoginPage({
    super.key,
    this.onSignUp,
    this.onGoogleSignIn,
  });

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _googleSigningIn = false;

  static const Color blue = Color(0xFF287BFF);

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _login() {
    if (_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Email and password sign-in is not connected yet. Continue with Google.',
          ),
        ),
      );
    }
  }

  Future<void> _continueWithGoogle() async {
    if (_googleSigningIn) return;
    final signIn = widget.onGoogleSignIn;
    if (signIn == null) {
      _showMessage('Google sign-in is not available on this screen.');
      return;
    }

    setState(() => _googleSigningIn = true);
    try {
      await signIn();
    } on Exception catch (error) {
      if (mounted) {
        _showMessage(
          error is ChronosAuthException
              ? error.message
              : 'Google sign-in failed. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _googleSigningIn = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  void _socialLogin(String provider) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$provider authentication will be added soon.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          // BACKGROUND LIGHTING
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 1.0,
                  colors: isDark
                      ? const [
                          Color(0xFF111318),
                          Color(0xFF080808),
                          Color(0xFF050505),
                        ]
                      : const [
                          Color(0xFFEAF2FF),
                          Color(0xFFF5F7FA),
                          Color(0xFFFFFFFF),
                        ],
                ),
              ),
            ),
          ),

          // BLUE AMBIENT GLOW
          Positioned(
            left: -120,
            top: 250,
            child: _glow(
              300,
              const Color(0xFF145DDB),
            ),
          ),

          Positioned(
            right: -150,
            bottom: 100,
            child: _glow(
              280,
              const Color(0xFF101D36),
            ),
          ),

          // MAIN LOGIN CONTENT
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 30,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    double width = MediaQuery.of(context).size.width;

                    double cardWidth = width > 700 ? 630 : width - 36;

                    return SizedBox(
                      width: cardWidth,
                      child: _loginCard(),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // AMBIENT GLOW
  Widget _glow(double size, Color color) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: 90,
        sigmaY: 90,
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.35),
        ),
      ),
    );
  }

  // GLASS LOGIN CARD
  Widget _loginCard() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final foreground = theme.colorScheme.onSurface;
    final muted = theme.colorScheme.onSurfaceVariant;
    return ClipRRect(
      borderRadius: BorderRadius.circular(34),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: 25,
          sigmaY: 25,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 34,
            vertical: 42,
          ),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: isDark
                  ? const [
                      Color(0xFF292C32),
                      Color(0xFF151515),
                      Color(0xFF101010),
                      Color(0xFF101010),
                    ]
                  : const [
                      Color(0xFFFFFFFF),
                      Color(0xFFF9FBFF),
                      Color(0xFFF5F7FA),
                      Color(0xFFF5F7FA),
                    ],
              stops: [0.0, 0.20, 0.50, 1.0],
            ),
            borderRadius: BorderRadius.circular(34),
            border: Border.all(
              color: foreground.withValues(alpha: 0.10),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.08),
                blurRadius: 40,
                spreadRadius: 5,
              ),
              BoxShadow(
                color: blue.withValues(alpha: 0.08),
                blurRadius: 45,
                spreadRadius: -5,
                offset: const Offset(-15, 0),
              ),
            ],
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // TITLE
                Text(
                  'Log in',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 54,
                    fontWeight: FontWeight.w400,
                    color: foreground,
                    letterSpacing: -1.5,
                  ),
                ),

                const SizedBox(height: 12),

                // DESCRIPTION
                Text(
                  'Log in to your account and seamlessly continue '
                  'managing your projects, ideas, and progress '
                  'just where you left off.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: muted,
                    fontSize: 15,
                    height: 1.5,
                    fontWeight: FontWeight.w400,
                  ),
                ),

                const SizedBox(height: 62),

                // EMAIL FIELD
                _inputField(
                  controller: _emailController,
                  hint: 'Enter your email address',
                  icon: Icons.mail_outline,
                  isPassword: false,
                ),

                const SizedBox(height: 13),

                // PASSWORD FIELD
                _inputField(
                  controller: _passwordController,
                  hint: 'Enter your password',
                  icon: Icons.lock_outline,
                  isPassword: true,
                ),

                const SizedBox(height: 64),

                // LOGIN BUTTON
                SizedBox(
                  width: double.infinity,
                  height: 62,
                  child: ElevatedButton(
                    onPressed: _login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(35),
                      ),
                    ),
                    child: Text(
                      'Log in',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w400,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 21),

                // SOCIAL LOGIN BUTTONS
                LayoutBuilder(
                  builder: (context, constraints) {
                    final buttons = [
                      _socialButton(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.facebook, color: muted, size: 20),
                            const SizedBox(width: 7),
                            Text('Facebook'),
                          ],
                        ),
                        onTap: () => _socialLogin('Facebook'),
                      ),
                      _socialButton(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_googleSigningIn)
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            else ...[
                              Text(
                                'G',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold,
                                  color: muted,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text('Google'),
                            ],
                          ],
                        ),
                        onTap: _continueWithGoogle,
                      ),
                      _socialButton(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.apple, color: muted, size: 21),
                            const SizedBox(width: 7),
                            Text('Apple'),
                          ],
                        ),
                        onTap: () => _socialLogin('Apple'),
                      ),
                    ];

                    if (constraints.maxWidth < 330) {
                      return Column(
                        children: buttons
                            .map(
                              (button) => Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: button,
                                ),
                              ),
                            )
                            .toList(),
                      );
                    }

                    return Row(
                      children: [
                        for (var index = 0;
                            index < buttons.length;
                            index++) ...[
                          if (index > 0) const SizedBox(width: 7),
                          Expanded(child: buttons[index]),
                        ],
                      ],
                    );
                  },
                ),

                const SizedBox(height: 22),

                // SIGN UP
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Didn’t have an account? ',
                      style: TextStyle(
                        color: muted,
                        fontSize: 14,
                      ),
                    ),
                    GestureDetector(
                      onTap: widget.onSignUp ??
                          () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Sign up page coming soon.'),
                              ),
                            );
                          },
                      child: Text(
                        'Sign up',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontSize: 14,
                          decoration: TextDecoration.underline,
                          decorationColor: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // INPUT FIELD
  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required bool isPassword,
  }) {
    final theme = Theme.of(context);
    return Container(
      height: 57,
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(35),
        border: Border.all(
          color: blue.withValues(alpha: 0.85),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: blue.withValues(alpha: 0.04),
            blurRadius: 10,
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        obscureText: isPassword && _obscurePassword,
        style: TextStyle(
          color: theme.colorScheme.onSurface,
          fontSize: 14,
        ),
        cursorColor: blue,
        keyboardType: isPassword
            ? TextInputType.visiblePassword
            : TextInputType.emailAddress,
        validator: (value) {
          if (value == null || value.trim().isEmpty) {
            return isPassword
                ? 'Please enter your password'
                : 'Please enter your email';
          }

          if (!isPassword &&
              !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(value.trim())) {
            return 'Enter a valid email address';
          }

          if (isPassword && value.length < 6) {
            return 'Password must be at least 6 characters';
          }

          return null;
        },
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 14,
          ),
          prefixIcon: Icon(
            icon,
            color: theme.colorScheme.onSurfaceVariant,
            size: 19,
          ),
          suffixIcon: isPassword
              ? IconButton(
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                  icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off,
                    color: blue,
                    size: 19,
                  ),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 18,
          ),
          errorStyle: const TextStyle(
            height: 0.1,
            fontSize: 0,
          ),
        ),
      ),
    );
  }

  // SOCIAL BUTTON
  Widget _socialButton({
    required Widget child,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(30),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Container(
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
            ),
          ),
          child: DefaultTextStyle(
            style: TextStyle(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

import 'dart:ui';
import 'package:flutter/material.dart';

import 'auth_service.dart';

class SignupPage extends StatefulWidget {
  final VoidCallback? onCreateAccount;
  final VoidCallback? onSignIn;
  final Future<void> Function()? onGoogleSignIn;

  const SignupPage({
    super.key,
    this.onCreateAccount,
    this.onSignIn,
    this.onGoogleSignIn,
  });

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();

  final TextEditingController _emailController = TextEditingController();

  final TextEditingController _phoneController = TextEditingController();

  final TextEditingController _countryController = TextEditingController();

  final TextEditingController _stateController = TextEditingController();

  final TextEditingController _addressController = TextEditingController();

  final TextEditingController _passwordController = TextEditingController();

  final TextEditingController _confirmPasswordController =
      TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _acceptedTerms = false;
  bool _termsError = false;
  bool _googleSigningIn = false;

  static const Color blue = Color(0xFF287BFF);

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _countryController.dispose();
    _stateController.dispose();
    _addressController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // CREATE ACCOUNT
  void _createAccount() {
    FocusScope.of(context).unfocus();

    bool valid = _formKey.currentState!.validate();

    setState(() {
      _termsError = !_acceptedTerms;
    });

    if (!valid || !_acceptedTerms) {
      return;
    }

    if (widget.onCreateAccount != null) {
      widget.onCreateAccount!();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Email and password account creation is not connected yet. Continue with Google.',
          ),
        ),
      );
    }
  }

  Future<void> _continueWithGoogle() async {
    FocusScope.of(context).unfocus();
    if (!_acceptedTerms) {
      setState(() => _termsError = true);
      return;
    }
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          // BACKGROUND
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

          // BLUE GLOW
          Positioned(
            left: -120,
            top: 200,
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

          // SIGNUP CONTENT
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
                      child: _signupCard(),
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

  // MAIN SIGNUP CARD
  Widget _signupCard() {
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
            vertical: 38,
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
                  'Sign Up',
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w400,
                    color: foreground,
                    letterSpacing: -1.5,
                  ),
                ),

                const SizedBox(height: 10),

                // DESCRIPTION
                Text(
                  'Please provide the details below to '
                  'create your account.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: muted,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 35),

                // FULL NAME
                _inputField(
                  controller: _nameController,
                  hint: 'Full Name',
                  icon: Icons.person_outline,
                ),

                const SizedBox(height: 12),

                // EMAIL
                _inputField(
                  controller: _emailController,
                  hint: 'Email Address',
                  icon: Icons.mail_outline,
                  keyboardType: TextInputType.emailAddress,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter your email address';
                    }

                    if (!RegExp(
                      r'^[^@]+@[^@]+\.[^@]+$',
                    ).hasMatch(value.trim())) {
                      return 'Enter a valid email';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                // PHONE
                _inputField(
                  controller: _phoneController,
                  hint: 'Phone Number',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter your phone number';
                    }

                    if (value.trim().length < 10) {
                      return 'Enter a valid phone number';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                // COUNTRY AND STATE
                Row(
                  children: [
                    Expanded(
                      child: _inputField(
                        controller: _countryController,
                        hint: 'Country',
                        icon: Icons.public,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _inputField(
                        controller: _stateController,
                        hint: 'State',
                        icon: Icons.location_on_outlined,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // ADDRESS
                _inputField(
                  controller: _addressController,
                  hint: 'Home Address',
                  icon: Icons.home_outlined,
                  maxLines: 2,
                ),

                const SizedBox(height: 12),

                // PASSWORD
                _inputField(
                  controller: _passwordController,
                  hint: 'New Password',
                  icon: Icons.lock_outline,
                  isPassword: true,
                  obscure: _obscurePassword,
                  onToggle: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Enter a password';
                    }

                    if (value.length < 6) {
                      return 'Minimum 6 characters required';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                // CONFIRM PASSWORD
                _inputField(
                  controller: _confirmPasswordController,
                  hint: 'Confirm Password',
                  icon: Icons.lock_outline,
                  isPassword: true,
                  obscure: _obscureConfirmPassword,
                  onToggle: () {
                    setState(() {
                      _obscureConfirmPassword = !_obscureConfirmPassword;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Confirm your password';
                    }

                    if (value != _passwordController.text) {
                      return 'Passwords do not match';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 20),

                // TERMS AND CONDITIONS
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 25,
                      height: 25,
                      child: Checkbox(
                        value: _acceptedTerms,
                        activeColor: blue,
                        checkColor: theme.colorScheme.onPrimary,
                        side: BorderSide(
                          color: theme.colorScheme.outline,
                        ),
                        onChanged: (value) {
                          setState(() {
                            _acceptedTerms = value ?? false;
                            _termsError = false;
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        children: [
                          Text(
                            'I agree with the ',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              _showInformation(
                                'Terms and Conditions',
                              );
                            },
                            child: Text(
                              'Terms and Conditions',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontSize: 12,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                          Text(
                            ' and ',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                            ),
                          ),
                          GestureDetector(
                            onTap: () {
                              _showInformation(
                                'Privacy Policy',
                              );
                            },
                            child: Text(
                              'Privacy Policy',
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontSize: 12,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                          Text(
                            ' of Chronos AI.',
                            style: TextStyle(
                              color: muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                if (_termsError)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Please accept the terms to continue.',
                        style: TextStyle(
                          color: Colors.redAccent,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 25),

                // CREATE ACCOUNT BUTTON
                SizedBox(
                  width: double.infinity,
                  height: 62,
                  child: ElevatedButton(
                    onPressed: _createAccount,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: theme.colorScheme.onPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(35),
                      ),
                    ),
                    child: Text(
                      'Create Account',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w400,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'OR',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),

                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: OutlinedButton.icon(
                    onPressed: _googleSigningIn ? null : _continueWithGoogle,
                    icon: _googleSigningIn
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            'G',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                    label: Text(
                      _googleSigningIn
                          ? 'Signing in with Google...'
                          : 'Continue with Google',
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // SIGN IN LINK
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Have an account? ',
                      style: TextStyle(
                        color: muted,
                        fontSize: 14,
                      ),
                    ),
                    GestureDetector(
                      onTap: widget.onSignIn,
                      child: Text(
                        'Sign in',
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontSize: 14,
                          decoration: TextDecoration.underline,
                          decorationColor: blue,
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

  // INPUT FIELD DESIGN
  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType keyboardType = TextInputType.text,
    bool isPassword = false,
    bool obscure = false,
    int maxLines = 1,
    VoidCallback? onToggle,
    String? Function(String?)? validator,
  }) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(
        minHeight: 57,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(30),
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
        keyboardType: keyboardType,
        obscureText: isPassword && obscure,
        maxLines: isPassword ? 1 : maxLines,
        style: TextStyle(
          color: theme.colorScheme.onSurface,
          fontSize: 14,
        ),
        cursorColor: blue,
        validator: validator ??
            (value) {
              if (value == null || value.trim().isEmpty) {
                return 'This field is required';
              }

              return null;
            },
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: theme.colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
          prefixIcon: Icon(
            icon,
            color: theme.colorScheme.onSurfaceVariant,
            size: 19,
          ),
          suffixIcon: isPassword
              ? IconButton(
                  onPressed: onToggle,
                  icon: Icon(
                    obscure ? Icons.visibility : Icons.visibility_off,
                    color: blue,
                    size: 19,
                  ),
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 18,
          ),
          errorStyle: const TextStyle(
            color: Colors.redAccent,
            fontSize: 11,
          ),
          errorMaxLines: 2,
        ),
      ),
    );
  }

  // TERMS INFORMATION
  void _showInformation(String title) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          title: Text(title),
          content: Text(
            'Chronos AI account policies will be provided here.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'Close',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

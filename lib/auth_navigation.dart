import 'dart:async';

import 'package:flutter/material.dart';

import 'app_store.dart';
import 'auth_service.dart';
import 'dashboard.dart';
import 'firebase_sync_service.dart';
import 'login.dart';
import 'route_names.dart';

class AuthNavigation extends StatefulWidget {
  const AuthNavigation({
    super.key,
    required this.authService,
    required this.cloudSync,
  });

  final ChronosAuthService authService;
  final ChronosCloudSync cloudSync;

  @override
  State<AuthNavigation> createState() => _AuthNavigationState();
}

class _AuthNavigationState extends State<AuthNavigation> {
  StreamSubscription<ChronosUser?>? _subscription;
  ChronosUser? _user;
  Object? _error;
  String? _syncError;
  bool _checkingAuth = true;

  @override
  void initState() {
    super.initState();
    widget.cloudSync.status.addListener(_cloudSyncChanged);
    _listenForAuthChanges();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    widget.cloudSync.status.removeListener(_cloudSyncChanged);
    super.dispose();
  }

  void _cloudSyncChanged() {
    if (mounted) setState(() => _syncError = widget.cloudSync.status.value);
  }

  void _listenForAuthChanges() {
    _subscription = widget.authService.authStateChanges.listen(
      (user) async {
        try {
          await ChronosStore.instance.setAuthenticatedUser(user);
          if (user == null) {
            await widget.cloudSync.stop();
          } else {
            try {
              await widget.cloudSync.startForUser(user);
            } on Exception catch (error) {
              _syncError = error.toString();
            }
          }
          if (!mounted) return;
          setState(() {
            _user = user;
            _checkingAuth = false;
            _error = null;
            _syncError ??= widget.cloudSync.status.value;
          });
        } on Exception catch (error) {
          if (!mounted) return;
          setState(() {
            _checkingAuth = false;
            _error = error;
          });
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        if (!mounted) return;
        setState(() {
          _checkingAuth = false;
          _error = error;
        });
      },
    );
  }

  Future<void> _signInWithGoogle() async {
    await widget.authService.signInWithGoogle();
  }

  Future<void> _retryCloudSync() async {
    final user = _user;
    if (user == null) return;
    try {
      await widget.cloudSync.startForUser(user);
    } on Exception catch (error) {
      if (mounted) setState(() => _syncError = error.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingAuth) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not check your sign-in status.'),
                const SizedBox(height: 12),
                Text(
                  '$_error',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () {
                    setState(() {
                      _checkingAuth = true;
                      _error = null;
                    });
                    _subscription?.cancel();
                    _listenForAuthChanges();
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_user != null) {
      if (_syncError == null) return const Dashboard();
      return Scaffold(
        body: Column(
          children: [
            MaterialBanner(
              content: Text('Cloud sync unavailable: $_syncError'),
              actions: [
                TextButton(
                  onPressed: _retryCloudSync,
                  child: const Text('Retry'),
                ),
              ],
            ),
            const Expanded(child: Dashboard()),
          ],
        ),
      );
    }

    return LoginPage(
      onGoogleSignIn: _signInWithGoogle,
      onSignUp: () => Navigator.pushNamed(context, ChronosRoutes.signup),
    );
  }
}

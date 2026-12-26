import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_web/web_only.dart' as web;
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/auth_api.dart';

class GoogleWebLoginButton extends StatefulWidget {
  const GoogleWebLoginButton({super.key, required this.onAuthenticated});
  final Future<void> Function() onAuthenticated;

  @override
  State<GoogleWebLoginButton> createState() => _GoogleWebLoginButtonState();
}

class _GoogleWebLoginButtonState extends State<GoogleWebLoginButton> {
  static Future<void>? _initialization;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _subscription;
  bool _ready = false;
  bool _failed = false;
  bool _handling = false;

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    try {
      // Web requires a Web application OAuth client ID (not serverClientId).
      _initialization ??= AuthApi.googleClientId().then(
        (id) => GoogleSignIn.instance.initialize(clientId: id),
      );
      try {
        await _initialization;
      } catch (_) {
        _initialization = null;
        rethrow;
      }
      if (!mounted) return;
      _subscription ??= GoogleSignIn.instance.authenticationEvents.listen(
        (event) {
          if (event is GoogleSignInAuthenticationEventSignIn) {
            unawaited(_handleSignIn(event.user.authentication.idToken));
          }
        },
        onError: (Object error) {
          if (!mounted) return;
          if (error is GoogleSignInException &&
              error.code == GoogleSignInExceptionCode.canceled) {
            return;
          }
          _showError('Google sign-in could not complete. Check the Google account and OAuth origin.');
        },
      );
      setState(() { _ready = true; _failed = false; });
    } catch (_) {
      if (mounted) setState(() { _ready = false; _failed = true; });
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleSignIn(String? token) async {
    if (!mounted || _handling) return;
    if (token == null || token.isEmpty) {
      _showError('Google did not return an identity token. Please try again.');
      return;
    }
    setState(() => _handling = true);
    try {
      final success = await context.read<AuthProvider>()
          .loginWithGoogleWebToken(context, token);
      if (success && mounted) await widget.onAuthenticated();
    } catch (_) {
      _showError('Sign-in could not finish. Please try again.');
    } finally {
      if (mounted) setState(() => _handling = false);
    }
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Column(
        children: [
          const Text('Google sign-in is unavailable. Check API HTTPS, CORS and OAuth configuration.'),
          TextButton(
            onPressed: () {
              setState(() => _failed = false);
              unawaited(_initialize());
            },
            child: const Text('Retry'),
          ),
        ],
      );
    }
    if (!_ready || _handling) {
      return const SizedBox(height: 48, child: Center(child: CircularProgressIndicator()));
    }
    // GIS must provide its own browser button. authenticate() is Android-only.
    return web.renderButton();
  }
}

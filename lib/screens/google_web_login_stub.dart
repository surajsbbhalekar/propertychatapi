import 'package:flutter/material.dart';

// Keeps native platform builds independent of browser-only GIS APIs.
class GoogleWebLoginButton extends StatelessWidget {
  const GoogleWebLoginButton({super.key, required this.onAuthenticated});
  final Future<void> Function() onAuthenticated;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

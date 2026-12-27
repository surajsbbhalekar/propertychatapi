import 'package:flutter/material.dart';
import 'session_gate.dart';

/// Kept only for older named-route callers. No splash animation or delay.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) => const SessionGate();
}

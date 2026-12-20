import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

import 'package:spot365/screens/main_home_tabs.dart';
import 'package:spot365/screens/onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _startupTimer;
  @override
  void initState() {
    super.initState();

    // 3 सेकंड बाद HomePage पर जाए
    _startupTimer = Timer(const Duration(seconds: 1), () async {
      final prefs = await SharedPreferences.getInstance();
      bool isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
      if (!mounted) return;
     /* Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const OnboardingScreen()),
      );*/
      if (isLoggedIn) {
        // Agar logged in hai toh Home page par bhejein
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const MainHomeTabs()),
        );
      } else {
        // Agar login nahi hai toh OnboardingScreen par bhejein
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const OnboardingScreen()),
        );
      }
    });
  }

  @override
  void dispose() {
    _startupTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Image.asset(
          'assets/spotthreesixtyfivelaunch.gif',
          width: 200,
          height: 200,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}

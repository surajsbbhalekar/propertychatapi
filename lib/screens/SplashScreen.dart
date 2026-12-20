import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

import 'package:spot365/HomePage.dart';
import 'package:spot365/screens/MainHomeTabs.dart';
import 'package:spot365/screens/OnboardingScreen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    // 3 सेकंड बाद HomePage पर जाए
    Timer(const Duration(seconds: 1), () async {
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

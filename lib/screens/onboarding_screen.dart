import 'dart:math';

import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:spot365/screens/auth_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _controller = PageController();
  bool isLastPage = false;
  bool startCircle = false;
  bool isNavigating = false;

  late AnimationController _centerAnim;
  late AnimationController _sideAnim;
  late Animation<double> _revealAnim;
  AnimationController? _revealController;

  Offset circleCenter = Offset.zero;

  @override
  void initState() {
    super.initState();

    _centerAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();

    _sideAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    _centerAnim.dispose();
    _sideAnim.dispose();
    _revealController?.dispose();
    super.dispose();
  }

  void _onNext(TapUpDetails details) {
    if (isNavigating) return;

    if (isLastPage) {
      RenderBox box = context.findRenderObject() as RenderBox;
      Offset tapPosition = box.globalToLocal(details.globalPosition);

      setState(() {
        circleCenter = tapPosition;
        startCircle = true;
        isNavigating = true;
      });

      // Start reveal animation
      _revealController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..forward();
      _revealAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
        CurvedAnimation(
          parent: _revealController!,
          curve: Curves.easeInOut,
        ),
      )..addListener(() {
        if (mounted) setState(() {});
      });

      // Navigate after reveal completes
      Future.delayed(const Duration(milliseconds: 900), () {
        if (!context.mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => const AuthScreen(),
          ),
        );
      });
    } else {
      _controller.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    // Compute the max radius for circular reveal
    final maxRadius = sqrt(size.width * size.width + size.height * size.height);

    return Scaffold(
      body: Stack(
        children: [
          // PageView content
          PageView(
            controller: _controller,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (index) {
              setState(() => isLastPage = index == 2);
              _centerAnim.forward(from: 0);
              _sideAnim.forward(from: 0);
            },
            children: [
              buildPage(
                bgColor: Colors.white,
                centerImage: 'assets/slider1.png',
                leftImage: 'assets/left.png',
                rightImage: 'assets/right.png',
                title: 'Welcome to Spot365',
                subtitle: 'Find and manage properties with ease.',
              ),
              buildPage(
                bgColor: Colors.white,
                centerImage: 'assets/slider1.png',
                leftImage: 'assets/left.png',
                rightImage: 'assets/right.png',
                title: 'Buy & Sell Property',
                subtitle: 'Connect buyers and sellers in one place.',
              ),
              buildPage(
                bgColor: Colors.white,
                centerImage: 'assets/slider1.png',
                leftImage: 'assets/left.png',
                rightImage: 'assets/right.png',
                title: 'Get Started Today',
                subtitle: 'Let’s explore the best properties around you!',
              ),
            ],
          ),

          // Bottom Controls
          Positioned(
            left: 20,
            right: 20,
            bottom: 40,
            child: Column(
              children: [
                SmoothPageIndicator(
                  controller: _controller,
                  count: 3,
                  effect: const WormEffect(
                    dotHeight: 10,
                    dotWidth: 10,
                    activeDotColor: Colors.green,
                    dotColor: Colors.grey,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton(
                      onPressed: () => _controller.jumpToPage(2),
                      child: const Text(
                        "Skip",
                        style: TextStyle(color: Colors.black54, fontSize: 16),
                      ),
                    ),
                    GestureDetector(
                      onTapUp: _onNext,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 25, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              isLastPage ? "Get Started" : "Next",
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_ios,
                                color: Colors.white, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 🔵 Circular Reveal Effect Overlay
          if (startCircle)
            AnimatedBuilder(
              animation: _revealAnim,
              builder: (context, child) {
                return ClipPath(
                  clipper: CircleRevealClipper(
                    center: circleCenter,
                    fraction: _revealAnim.value,
                    maxRadius: maxRadius,
                  ),
                  child: Container(color: Colors.green),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget buildPage({
    required Color bgColor,
    required String centerImage,
    required String leftImage,
    required String rightImage,
    required String title,
    required String subtitle,
  }) {
    final size = MediaQuery.of(context).size;

    return Container(
      color: bgColor,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Left Image
          Positioned(
            top: size.height * 0.30,
            left: 0,
            child: FadeTransition(
              opacity: _sideAnim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(-0.3, 0),
                  end: Offset.zero,
                ).animate(_sideAnim),
                child: Image.asset(leftImage, width: 110, fit: BoxFit.contain),
              ),
            ),
          ),

          // Right Image
          Positioned(
            bottom: size.height * 0.32,
            right: 0,
            child: FadeTransition(
              opacity: _sideAnim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.3, 0),
                  end: Offset.zero,
                ).animate(_sideAnim),
                child: Image.asset(rightImage, width: 110, fit: BoxFit.contain),
              ),
            ),
          ),

          // Center Image
          ScaleTransition(
            scale: _centerAnim,
            child: Image.asset(centerImage, width: 320),
          ),

          // Text Content
          Positioned(
            bottom: 130,
            left: 20,
            right: 20,
            child: Column(
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.black54,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 🔷 Custom clipper for circular reveal effect
class CircleRevealClipper extends CustomClipper<Path> {
  final Offset center;
  final double fraction;
  final double maxRadius;

  CircleRevealClipper({
    required this.center,
    required this.fraction,
    required this.maxRadius,
  });

  @override
  Path getClip(Size size) {
    final path = Path();
    double radius = maxRadius * fraction;
    path.addOval(Rect.fromCircle(center: center, radius: radius));
    return path;
  }

  @override
  bool shouldReclip(CircleRevealClipper oldClipper) =>
      oldClipper.fraction != fraction;
}

import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/auth_provider.dart';
import '../providers/language_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_urls.dart';
import 'qa_login_panel.dart';
import 'main_home_tabs.dart';
import 'google_web_login_stub.dart'
    if (dart.library.js_interop) 'google_web_login.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeInOut);
    _animCtrl.forward();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _completeLogin(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', true);
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const MainHomeTabs()), (_) => false);
  }

  Future<void> _googleSignIn(BuildContext context) async {
    final success = await context.read<AuthProvider>().loginWithGoogle(context);
    if (success && context.mounted) await _completeLogin(context);
  }

  Future<bool> _qaSignIn(String mobile, String password) async {
    if (!kIsWeb || !ApiUrls.qaLoginEnabled) return false;
    final success = await context.read<AuthProvider>().login(context, mobile, password);
    if (success && mounted) await _completeLogin(context);
    return success;
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageProvider>(context);
    final theme = Provider.of<ThemeProvider>(context);
    final auth = Provider.of<AuthProvider>(context);

    final bool isHindi = lang.isHindi;
    final bool isDark = theme.isDark;
    final size = MediaQuery.of(context).size;

    final bgGradient = isDark
        ? const LinearGradient(colors: [Color(0xFF111E19), Color(0xFF203A30), Color(0xFF193D31)])
        : const LinearGradient(
      colors: [Color(0xFFE1F3EB), Color(0xFFFFFFFF)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Container(decoration: BoxDecoration(gradient: bgGradient)),

          // floating glass circles
          Positioned(top: -80, left: -40, child: _bgCircle(160, Colors.white.withValues(alpha: 0.15))),
          Positioned(bottom: -100, right: -60, child: _bgCircle(220, Colors.white.withValues(alpha: 0.1))),

          // animated glass form
          Center(
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 80),
              child: FadeTransition(
                opacity: _fadeAnim,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 600),
                  transitionBuilder: (child, anim) =>
                      ScaleTransition(scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack), child: child),
                  child: _buildGlassCard(size, isDark, isHindi, auth),
                ),
              ),
            ),
          ),

          // dark mode toggle
          Positioned(
            top: 16,
            left: 16,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: IconButton(
                key: ValueKey(isDark),
                icon: Icon(isDark ? Icons.wb_sunny_rounded : Icons.nightlight_round,
                    color: isDark ? Colors.white70 : Colors.black87),
                onPressed: () => theme.toggleTheme(),
              ),
            ),
          ),

          // language switcher
          Positioned(
            top: 16,
            right: 16,
            child: GestureDetector(
              onTap: () => lang.toggleLanguage(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white12 : Colors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
                  boxShadow: [
                    BoxShadow(
                      color: isDark ? Colors.black45 : Colors.white70,
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  isHindi ? "ENGLISH" : "हिन्दी",
                  style: TextStyle(
                    color: isDark ? Colors.white70 : Colors.black87,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGlassCard(Size size, bool isDark, bool isHindi, AuthProvider auth) {
    return Container(
      width: size.width * 0.9,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: isDark ? 0.05 : 0.3),
            Colors.white.withValues(alpha: isDark ? 0.02 : 0.15),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 30, offset: const Offset(0, 10)),
          BoxShadow(color: Colors.white.withValues(alpha: 0.15), blurRadius: 10, offset: const Offset(-5, -5)),
        ],
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
        child: Column(
            children: [
              Icon(Icons.home_rounded, size: 72, color: isDark ? Colors.greenAccent : Colors.green.shade700),
              const SizedBox(height: 10),
              Text(
                isHindi ? 'Spot365 में स्वागत है' : 'Welcome to Spot365',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 24),

              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
                const SizedBox(height: 14),
                SizedBox(width: double.infinity, height: 50, child: OutlinedButton(
                  onPressed: auth.loading ? null : () => _googleSignIn(context),
                  style: OutlinedButton.styleFrom(backgroundColor: isDark ? const Color(0xff24382e) : Colors.white, foregroundColor: isDark ? Colors.white : const Color(0xff17342b), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: auth.loading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : Text(isHindi ? 'Google से जारी रखें' : 'Continue with Google', style: const TextStyle(fontWeight: FontWeight.w600)),
                )),
              ],
              if (kIsWeb && ApiUrls.qaLoginEnabled)
                QaLoginPanel(onLogin: _qaSignIn),
              if (kIsWeb && !ApiUrls.qaLoginEnabled)
                GoogleWebLoginButton(onAuthenticated: () => _completeLogin(context)),
              if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android)
                Text(isHindi ? 'Google लॉगिन Android और वेब पर उपलब्ध है।' : 'Google sign-in is available on Android and web.'),
            ],
          ),
      ),
    );
  }

  Widget _bgCircle(double size, Color color) {
    return Container(
      height: size,
      width: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}

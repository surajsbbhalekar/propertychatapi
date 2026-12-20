import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/auth_provider.dart';
import '../providers/language_provider.dart';
import '../providers/theme_provider.dart';
import 'main_home_tabs.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  bool isLogin = true;
  bool showPassword = false;
  bool showConfirmPassword = false;

  late AnimationController _animCtrl;
  late Animation<double> _fadeAnim;

  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ScrollController _scrollController = ScrollController();

  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController phoneCtrl = TextEditingController();
  final TextEditingController emailCtrl = TextEditingController();
  final TextEditingController passCtrl = TextEditingController();
  final TextEditingController confirmCtrl = TextEditingController();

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
    nameCtrl.dispose();
    phoneCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    confirmCtrl.dispose();
    super.dispose();
  }

  void toggleMode() {
    setState(() {
      isLogin = !isLogin;
      _formKey = GlobalKey<FormState>();
    });
    _animCtrl.reset();
    _animCtrl.forward();
  }

  String? _validateEmail(String? v, bool isHindi) {
    //if (v == null || v.trim().isEmpty) return isHindi ? "कृपया ईमेल दर्ज करें" : "Please enter email";
    //if (!v.contains('@') || !v.contains('.')) return isHindi ? "सही ईमेल दर्ज करें" : "Enter valid email";
    return null;
  }

  String? _validatePassword(String? v, bool isHindi) {
    if (v == null || v.isEmpty) return isHindi ? "कृपया पासवर्ड दर्ज करें" : "Please enter password";
    if (v.length < 6) return isHindi ? "कम से कम 6 अक्षर" : "Minimum 6 characters";
    return null;
  }

  Future<void> _submit(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    final success = isLogin
        ? await auth.login(context, emailCtrl.text.trim(), passCtrl.text)
        : await auth.register(
            context, nameCtrl.text.trim(), emailCtrl.text.trim(),
            phoneCtrl.text.trim(), passCtrl.text,
          );

    if (!success || !context.mounted) return;
    await _completeLogin(context);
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
      key: ValueKey(isLogin),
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
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              Icon(Icons.home_rounded, size: 72, color: isDark ? Colors.greenAccent : Colors.green.shade700),
              const SizedBox(height: 10),
              Text(
                isLogin
                    ? (isHindi ? "वापस स्वागत है 👋" : "Welcome Back 👋")
                    : (isHindi ? "खाता बनाएँ 🏡" : "Create Account 🏡"),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 24),

              if (!isLogin) _glassField(Icons.person_outline, isHindi ? "पूरा नाम" : "Full Name", nameCtrl, isDark),
              if (!isLogin) const SizedBox(height: 16),
              if (!isLogin)
                _glassField(Icons.phone_android, isHindi ? "मोबाइल नंबर" : "Mobile", phoneCtrl, isDark,
                    keyboardType: TextInputType.phone, validator: (v) {
                      if (v == null || v.isEmpty) return isHindi ? "कृपया मोबाइल नंबर डालें" : "Please enter mobile";
                      if (v.length != 10) return isHindi ? "सही मोबाइल नंबर डालें" : "Enter valid mobile";
                      return null;
                    }),
              if (!isLogin) const SizedBox(height: 16),

              _glassField(Icons.email_outlined, isHindi ? "ईमेल" : "Email", emailCtrl, isDark,
                  keyboardType: TextInputType.phone, validator: (v) => _validateEmail(v, isHindi)),
              const SizedBox(height: 16),

              _passwordField(Icons.lock_outline, isHindi ? "पासवर्ड" : "Password", passCtrl, isDark, showPassword,
                      (v) => _validatePassword(v, isHindi), onToggle: () {
                    setState(() => showPassword = !showPassword);
                  }),
              if (!isLogin) const SizedBox(height: 16),
              if (!isLogin)
                _passwordField(Icons.lock_outline, isHindi ? "पासवर्ड की पुष्टि करें" : "Confirm Password",
                    confirmCtrl, isDark, showConfirmPassword, (v) {
                      if (v != passCtrl.text) return isHindi ? "पासवर्ड मेल नहीं खा रहा" : "Passwords do not match";
                      return null;
                    }, onToggle: () {
                      setState(() => showConfirmPassword = !showConfirmPassword);
                    }),
              const SizedBox(height: 28),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: auth.loading ? null : () => _submit(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? Colors.greenAccent.shade400 : Colors.green.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
                    elevation: 10,
                    shadowColor: Colors.green.withValues(alpha: 0.4),
                  ),
                  child: auth.loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                    isLogin ? (isHindi ? "लॉगिन करें" : "Login") : (isHindi ? "साइन अप करें" : "Sign Up"),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
                const SizedBox(height: 14),
                SizedBox(width: double.infinity, height: 50, child: OutlinedButton(
                  onPressed: auth.loading ? null : () => _googleSignIn(context),
                  style: OutlinedButton.styleFrom(backgroundColor: isDark ? const Color(0xff24382e) : Colors.white, foregroundColor: isDark ? Colors.white : const Color(0xff17342b), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  child: Text(isHindi ? 'Google से जारी रखें' : 'Continue with Google', style: const TextStyle(fontWeight: FontWeight.w600)),
                )),
              ],
              const SizedBox(height: 18),
              GestureDetector(
                onTap: toggleMode,
                child: Text(
                  isLogin
                      ? (isHindi ? "नया खाता बनाएँ" : "Create account")
                      : (isHindi ? "पहले से खाता है? लॉगिन करें" : "Already have an account? Login"),
                  style: TextStyle(color: Colors.green.shade700, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _glassField(IconData icon, String hint, TextEditingController controller, bool isDark,
      {TextInputType? keyboardType, String? Function(String?)? validator}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: isDark ? 0.08 : 0.3),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
      ),
      child: TextFormField(
        controller: controller,
        validator: validator,
        keyboardType: keyboardType,
        style: TextStyle(color: isDark ? Colors.white : Colors.black87),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: isDark ? Colors.white70 : Colors.black54),
          hintText: hint,
          hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
      ),
    );
  }

  Widget _passwordField(IconData icon, String hint, TextEditingController controller, bool isDark, bool show,
      String? Function(String?)? validator,
      {VoidCallback? onToggle}) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: isDark ? 0.08 : 0.3),
        border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
      ),
      child: TextFormField(
        controller: controller,
        obscureText: !show,
        validator: validator,
        style: TextStyle(color: isDark ? Colors.white : Colors.black87),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: isDark ? Colors.white70 : Colors.black54),
          suffixIcon: IconButton(
            icon: Icon(show ? Icons.visibility : Icons.visibility_off,
                color: isDark ? Colors.white70 : Colors.black54),
            onPressed: onToggle,
          ),
          hintText: hint,
          hintStyle: TextStyle(color: isDark ? Colors.white54 : Colors.black45),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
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

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/auth_provider.dart';
import '../providers/language_provider.dart';
import '../providers/theme_provider.dart';
import '../services/api_urls.dart';
import 'qa_login_panel.dart';
import '../ui/spot_theme.dart';
import '../ui/spot_mobile.dart';
import 'main_home_tabs.dart';
import 'google_web_login_stub.dart'
    if (dart.library.js_interop) 'google_web_login.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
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

  bool get _qaAvailable => ApiUrls.qaLoginEnabled && (kIsWeb || defaultTargetPlatform == TargetPlatform.android);

  Future<bool> _qaSignIn(String mobile, String password) async {
    if (!_qaAvailable) return false;
    final success = await context.read<AuthProvider>().login(context, mobile, password);
    if (success && mounted) await _completeLogin(context);
    return success;
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();
    final theme = context.watch<ThemeProvider>();
    final auth = context.watch<AuthProvider>();
    final scheme = Theme.of(context).colorScheme;
    final hindi = lang.isHindi;
    return Scaffold(
      backgroundColor: SpotTheme.wall(context),
      body: SafeArea(child: LayoutBuilder(builder: (context, bounds) {
        final wide = SpotLayout.desktop(bounds.maxWidth);
        if (!wide) {
          return ColoredBox(color: scheme.surface, child: Center(child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                Container(width: 80, height: 80, decoration: BoxDecoration(
                  color: scheme.primaryContainer, borderRadius: BorderRadius.circular(24)),
                  child: Icon(Icons.home_work_outlined, size: 42, color: scheme.onPrimaryContainer)),
                const SizedBox(height: 12),
                _login(context, auth, theme, hindi),
              ],
            )),
          )));
        }
        return Center(child: SingleChildScrollView(
          padding: EdgeInsets.all(wide ? 32 : 18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Material(
              color: scheme.surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: scheme.outlineVariant)),
              clipBehavior: Clip.antiAlias,
              child: Flex(direction: wide ? Axis.horizontal : Axis.vertical,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (wide)
                    SizedBox(width: 330, child: Container(
                      constraints: const BoxConstraints(minHeight: 540),
                      padding: const EdgeInsets.all(36),
                      color: SpotTheme.rail,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Row(children: [Icon(Icons.home_work_outlined, color: Colors.white, size: 34),
                          SizedBox(width: 10), Text('Spot365', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 24))]),
                        const SizedBox(height: 72),
                        const Icon(Icons.maps_home_work_outlined, color: Color(0xffb5e3cf), size: 82),
                        const SizedBox(height: 24),
                        Text(hindi ? 'अपनी प्रॉपर्टी कम्युनिटी से जुड़ें' : 'Connect with your property community.',
                          style: const TextStyle(color: Colors.white, fontSize: 31, fontWeight: FontWeight.w700, height: 1.15)),
                        const SizedBox(height: 20),
                        const Text('Groups, properties and conversations — all in one place.', style: TextStyle(color: Color(0xffc7e8dc), height: 1.6)),
                      ]),
                    )),
                  if (wide) Expanded(child: _login(context, auth, theme, hindi))
                  else _login(context, auth, theme, hindi),
                ],
              ),
            ),
          ),
        ));
      })),
    );
  }

  Widget _login(BuildContext context, AuthProvider auth, ThemeProvider theme, bool hindi) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(26, 20, 26, 30),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(Icons.home_work_outlined, color: scheme.primary, size: 28),
          const SizedBox(width: 8),
          Text('Spot365', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: scheme.primary)),
          const Spacer(),
          TextButton(onPressed: context.read<LanguageProvider>().toggleLanguage, child: Text(hindi ? 'EN' : 'हिन्दी')),
          IconButton(tooltip: 'Change theme', onPressed: theme.toggleTheme,
            icon: Icon(theme.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined)),
        ]),
        const SizedBox(height: 16),
        Text(hindi ? 'लॉग इन या साइन अप करें' : 'Log in or sign up', textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 24),
        Text(hindi ? 'Spot365 में स्वागत है' : 'Welcome to Spot365', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -.6)),
        const SizedBox(height: 8),
        Text(hindi ? 'अपनी प्रॉपर्टी कम्युनिटी से जुड़ें।' : 'Connect with your property community.', style: TextStyle(color: scheme.onSurfaceVariant, height: 1.5)),
        const SizedBox(height: 26),
        if (!_qaAvailable && !kIsWeb && defaultTargetPlatform == TargetPlatform.android)
          SizedBox(height: 50, child: OutlinedButton(
            onPressed: auth.loading ? null : () => _googleSignIn(context),
            child: auth.loading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) :
              Text(hindi ? 'Google से जारी रखें' : 'Continue with Google', style: const TextStyle(fontWeight: FontWeight.w600)),
          )),
        if (_qaAvailable) QaLoginPanel(onLogin: _qaSignIn),
        if (kIsWeb && !_qaAvailable) GoogleWebLoginButton(onAuthenticated: () => _completeLogin(context)),
        if (!kIsWeb && defaultTargetPlatform != TargetPlatform.android)
          Text(hindi ? 'Google लॉगिन Android और वेब पर उपलब्ध है।' : 'Google sign-in is available on Android and web.'),
      ]),
    );
  }
}

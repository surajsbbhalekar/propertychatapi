import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleProvider with ChangeNotifier {
  Locale _locale = const Locale('en', 'US'); // Default locale
  static const String _languageKey = 'selectedLanguage'; // Key for SharedPreferences

  Locale get locale => _locale;

  // Load saved language from SharedPreferences
  Future<void> loadLocale() async {
    final prefs = await SharedPreferences.getInstance();
    String? languageCode = prefs.getString(_languageKey);

    if (languageCode != null) {
      _locale = Locale(languageCode);
      notifyListeners(); // Notify listeners to update the UI
    }
  }

  // Set and save new language
  void setLocale(Locale locale) async {
    if (_locale.languageCode != locale.languageCode) {
      _locale = locale;
      notifyListeners(); // Notify listeners about the change

      // Save the selected language in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languageKey, locale.languageCode);
    }
  }
}

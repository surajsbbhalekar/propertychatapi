import 'dart:ui'; // Required for ImageFilter.blur

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:responsive_sizer/responsive_sizer.dart';
import 'package:spot365/components/Colors.dart';
import 'package:spot365/components/CustomLoader.dart';
import 'package:spot365/providers/LanguageProvider.dart';
import 'package:spot365/utill/routes_name.dart';

class LanguageSelectionScreen extends StatefulWidget {
  const LanguageSelectionScreen({super.key});

  @override
  _LanguageSelectionScreenState createState() =>
      _LanguageSelectionScreenState();
}

class _LanguageSelectionScreenState extends State<LanguageSelectionScreen> {
  String? _selectedLanguage = 'English (device\'s language)';
  bool _isLoading = false; // Loading state

  @override
  Widget build(BuildContext context) {
    // Access the LocaleProvider to get the current locale
    final localeProvider = Provider.of<LocaleProvider>(context);
    final currentLocale = localeProvider.locale;

    return Scaffold(
      backgroundColor:Theme.of(context).brightness == Brightness.light
          ? AppColors.white
          : AppColors.greyBackground,
      appBar: AppBar(
        backgroundColor:Theme.of(context).brightness == Brightness.light
            ? AppColors.white
            : AppColors.greyBackground,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Stack(
        children: [
          // Background image that is cut halfway with a blur effect
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SizedBox(
              height: 26.h, // Show only 25% of screen height
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Background image
                  Image.asset(
                    'assets/images/bg.png',
                    height: 40.h,
                    color: AppColors.green,
                  ),
                  // Blur effect applied to the image
                ],
              ),
            ),
          ),
          // Foreground content: Text and language selection list
          Padding(
            padding:  EdgeInsets.all(16.sp),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Spacer(flex: 3),
                Text(
                  'welcomeMessage'.tr(),
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold,),
                ),
                SizedBox(height: 1.h),
                Text(
                  'chooseLanguage'.tr(),
                  style: const TextStyle(fontSize: 16, color: Colors.grey),
                ),
                SizedBox(height: 3.h),
                LanguageTile(
                  language: 'English (device\'s language)',
                  selected: currentLocale.languageCode == 'en',
                  onTap: () {
                    const newLocale = Locale('en', 'US');
                    localeProvider.setLocale(newLocale); // Update the LocaleProvider
                    context.setLocale(newLocale); // Notify EasyLocalization
                  },
                ),
                LanguageTile(
                  language: 'हिन्दी',
                  subtitle: 'Hindi',
                  selected: currentLocale.languageCode == 'hi',
                  onTap: () {
                    const newLocale = Locale('hi', 'IN');
                    localeProvider.setLocale(newLocale); // Update the LocaleProvider
                    context.setLocale(newLocale); // Notify EasyLocalization
                  },
                ),
                const Spacer(flex: 3),
                Align(
                  alignment: Alignment.bottomRight,
                  child: FloatingActionButton(
                    backgroundColor: Theme.of(context).brightness == Brightness.light
                        ? AppColors.badgecolor
                        : AppColors.green,
                    onPressed: _isLoading
                        ? null
                        : () async {
                      setState(() {
                        _isLoading = true;
                      });

                      await Future.delayed(const Duration(seconds: 2));

                      if (mounted) {
                        setState(() {
                          _isLoading = false;
                        });

                        Navigator.pushNamed(context, RoutesName.Login);
                      }
                    },
                    child: _isLoading
                        ? const CustomLoader(
                      width: 24,
                      height: 24,
                    )
                        : const Icon(Icons.arrow_forward, color: AppColors.white),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Method to handle language selection
  void _onLanguageSelected(String language) {
    setState(() {
      _selectedLanguage = language;
    });
  }
}

// LanguageTile widget for each language option
class LanguageTile extends StatelessWidget {
  final String language;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  const LanguageTile({super.key,
    required this.language,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(
        language,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
      ),
      subtitle: subtitle != null ? Text(subtitle!) : null,
      trailing: selected
          ?  Icon(Icons.radio_button_checked, color: Theme.of(context).brightness == Brightness.light
          ? AppColors.badgecolor
          : AppColors.green,)
          : const Icon(Icons.radio_button_unchecked),
      onTap: onTap,
    );
  }
}

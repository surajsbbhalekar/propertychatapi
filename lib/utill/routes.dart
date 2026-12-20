

import 'package:flutter/material.dart';
import 'package:spot365/screens/auth_screen.dart';
import 'package:spot365/screens/language_selection_screen.dart';
import 'package:spot365/screens/main_home_tabs.dart';
import 'package:spot365/screens/splash_screen.dart';
import 'package:spot365/utill/routes_name.dart';

class Routes {

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case RoutesName.homePage:
    return MaterialPageRoute(builder: (_) => const MainHomeTabs());
    case RoutesName.languagePage:
        return MaterialPageRoute(builder: (_) => const LanguageSelectionScreen());
      case RoutesName.splash:
        return MaterialPageRoute(builder:(_)=>const SplashScreen());
      case RoutesName.login:
        return MaterialPageRoute(builder:(_)=>const AuthScreen());
      default:
        return _errorRoute();
    }
  }


    static Route<dynamic> _errorRoute() {
      return MaterialPageRoute(builder: (_) {
        return const Scaffold(
          body: Center(child: Text("")),
        );
      });
    }
  }
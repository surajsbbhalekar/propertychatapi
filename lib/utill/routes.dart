

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:spot365/screens/AuthScreen.dart';
import 'package:spot365/screens/LanguageSelectionScreen.dart';
import 'package:spot365/screens/MainHomeTabs.dart';
import 'package:spot365/screens/SplashScreen.dart';
import 'package:spot365/utill/routes_name.dart';

class Routes {

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case RoutesName.homePage:
    return MaterialPageRoute(builder: (_) => const MainHomeTabs());
    case RoutesName.LanguagePage:
        return MaterialPageRoute(builder: (_) => const LanguageSelectionScreen());
      case RoutesName.splash:
        return MaterialPageRoute(builder:(_)=>const SplashScreen());
      case RoutesName.Login:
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
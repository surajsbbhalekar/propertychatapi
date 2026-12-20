import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:provider/provider.dart';
import 'package:spot365/providers/theme_provider.dart';
import 'package:spot365/providers/auth_provider.dart';
import 'package:spot365/providers/group_provider.dart';
import 'package:spot365/providers/group_search_provider.dart';
import 'package:spot365/providers/language_provider.dart';
import 'package:spot365/providers/property_provider.dart';
import 'package:spot365/providers/credit_provider.dart';
import 'package:spot365/providers/chat_provider.dart';
import 'package:spot365/providers/conversation_provider.dart';
import 'package:spot365/screens/splash_screen.dart';
import 'package:spot365/services/api_urls.dart';
import 'package:spot365/utill/routes.dart';

void main() async{
  ApiUrls.validateReleaseConfiguration();
  WidgetsFlutterBinding.ensureInitialized();
  await FlutterLocalization.instance.ensureInitialized();
  await EasyLocalization.ensureInitialized();

  runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ChangeNotifierProvider(create: (_) => GroupProvider()),
          ChangeNotifierProvider(create: (_) => PropertyProvider()),
          ChangeNotifierProvider(create: (_) => CreditProvider()),
          ChangeNotifierProvider(create: (_) => ChatProvider()),
          ChangeNotifierProvider(create: (_) => ConversationProvider()),
          ChangeNotifierProvider(create: (_) => GroupSearcProvider())


        ],
        child: const MyApp(),
      ));


}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
        debugShowCheckedModeBanner: false,
        themeMode: themeProvider.isDark ? ThemeMode.dark : ThemeMode.light,
        darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF168B61), brightness: Brightness.dark), scaffoldBackgroundColor: const Color(0xFF18241F), useMaterial3: true),
        theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF168B61)), scaffoldBackgroundColor: Colors.white, useMaterial3: true),
      title: 'Spot365',
      /*theme: ThemeData(

        //colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        // ),*/

        onGenerateRoute: Routes.generateRoute,
        home: const SplashScreen(),
    );
  }
}


import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'config/app_config.dart';
import 'screens/jobs_web_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppConfig.brandNavy,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const JobsInKLApp());
}

/// Root widget for the JobsInKL Android and iOS application.
class JobsInKLApp extends StatelessWidget {
  const JobsInKLApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppConfig.brandNavy,
          primary: AppConfig.brandNavy,
          secondary: AppConfig.brandGreen,
        ),
        scaffoldBackgroundColor: Colors.white,
      ),
      home: const JobsWebScreen(),
    );
  }
}

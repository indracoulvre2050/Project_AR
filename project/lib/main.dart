import 'package:flutter/material.dart';
import 'package:device_preview/device_preview.dart';
import 'package:project/screens/welcome_screen.dart';

void main() {
  runApp(
    DevicePreview(
      enabled: true,
      builder: (context) => const ArFurnitureApp(),
    ),
  );
}

class ArFurnitureApp extends StatelessWidget {
  const ArFurnitureApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      useInheritedMediaQuery: true,
      locale: DevicePreview.locale(context),
      builder: DevicePreview.appBuilder,
      theme: ThemeData(
        fontFamily: 'Roboto',
      ),
      home: const WelcomeScreen(),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'screens/connection_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    // ProviderScope is required for Riverpod state management
    const ProviderScope(
      child: ChurchRemoteApp(),
    ),
  );
}

class ChurchRemoteApp extends StatelessWidget {
  const ChurchRemoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Olive Remote',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        // Pure OLED Black to save battery on stage and reduce glare
        scaffoldBackgroundColor: const Color(0xFF000000),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF111111),
          elevation: 0,
        ),
        useMaterial3: true,
      ),
      // The app boots straight into the local Wi-Fi scanner
      home: const ConnectionScreen(),
    );
  }
}
import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() async {
  // Assure l'initialisation correcte des liaisons Flutter pour SQLite et les plugins locaux
  WidgetsFlutterBinding.ensureInitialized();
  
  runApp(const PdfToolsApp());
}

class PdfToolsApp extends StatelessWidget {
  const PdfToolsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'File Resolve',
      debugShowCheckedModeBanner: false,
      // Configuration du thème clair
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue.shade800,
        brightness: Brightness.light,
      ),
      // Configuration du thème sombre
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.blue.shade800,
        brightness: Brightness.dark,
      ),
      // Adaptation automatique au choix du système d'exploitation
      themeMode: ThemeMode.system,
      home: const HomeScreen(),
    );
  }
}

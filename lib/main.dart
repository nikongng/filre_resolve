import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'package:provider/provider.dart';
import 'providers/theme_provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

Future<void> main() async {
  // Assure l'initialisation correcte des liaisons Flutter pour SQLite et les plugins locaux
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');

  runApp(const PdfToolsApp());
}

class PdfToolsApp extends StatelessWidget {
  const PdfToolsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ThemeProvider(),
      child: Consumer<ThemeProvider>(builder: (context, theme, _) {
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
          // Mode de thème contrôlé par le provider
          themeMode: theme.mode,
          home: const HomeScreen(),
        );
      }),
    );
  }
}

import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/pdf_viewer_screen.dart';
import 'package:provider/provider.dart';
import 'providers/theme_provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

String? extractInitialPdfPath(List<String> args) {
  for (int i = 0; i < args.length; i++) {
    final trimmed = args[i].trim();
    if (trimmed.isEmpty) continue;

    if (trimmed.startsWith('--file=')) {
      final path = trimmed.substring('--file='.length).trim();
      if (path.toLowerCase().endsWith('.pdf')) return path;
      continue;
    }

    if (trimmed == '--file' && i + 1 < args.length) {
      final path = args[i + 1].trim();
      if (path.toLowerCase().endsWith('.pdf')) return path;
      continue;
    }

    if (trimmed.toLowerCase().endsWith('.pdf')) {
      return trimmed;
    }
  }

  return null;
}

Future<void> main(List<String> args) async {
  // Assure l'initialisation correcte des liaisons Flutter pour SQLite et les plugins locaux
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('dotenv load skipped: $e');
  }

  final initialPdfPath = extractInitialPdfPath(args);
  runApp(PdfToolsApp(initialPdfPath: initialPdfPath));
}

class PdfToolsApp extends StatelessWidget {
  final String? initialPdfPath;

  const PdfToolsApp({super.key, this.initialPdfPath});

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
          home: initialPdfPath != null && initialPdfPath!.toLowerCase().endsWith('.pdf')
              ? PdfViewerScreen(initialPdfPath: initialPdfPath)
              : const HomeScreen(),
        );
      }),
    );
  }
}

import 'dart:async';
import 'dart:io';
import 'dart:ui'; 

import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'screens/pdf_viewer_screen.dart';
import 'package:provider/provider.dart';
import 'providers/theme_provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'env_config.dart';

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
  // Le bloc try-catch enveloppe TOUT. Si ça crashe avant runApp, 
  // l'application ne restera pas coincée en arrière-plan.
  try {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.dumpErrorToConsole(details);
      FlutterError.presentError(details);
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      debugPrint('Erreur asynchrone interceptée : $error');
      return true; 
    };

    String pJoin(String a, String b) {
      if (a.endsWith(Platform.pathSeparator)) return '$a$b';
      return '$a${Platform.pathSeparator}$b';
    }

    String? findEnvPath() {
      try {
        final candidates = <String>[
          Directory.current.path
        ];
        
        var dir = Directory.current;
        for (int i = 0; i < 6; i++) {
          final parent = dir.parent;
          if (parent.path == dir.path) break;
          candidates.add(parent.path);
          dir = parent;
        }
        
        try {
          final execDir = File(Platform.resolvedExecutable).parent.path;
          candidates.add(execDir);
        } catch (_) {}

        for (final c in candidates) {
          final p = pJoin(c, '.env');
          final f = File(p);
          if (f.existsSync()) return f.path;
        }
      } catch (e) {
        // ignore
      }
      return null;
    }

    final found = findEnvPath();
    if (found != null) {
      // Sécuriser l'appel à EnvConfig qui pourrait générer une erreur fatale
      try {
        EnvConfig.loadFromFile(found);
        await dotenv.load(fileName: found);
        debugPrint('.env chargé depuis : $found');
      } catch (e) {
        debugPrint('Impossible de charger .env depuis $found — Fallback manuel activé.');
      }
    } else {
      debugPrint('.env non trouvé — chargement ignoré.');
    }

    final initialPdfPath = extractInitialPdfPath(args);
    
    // Lancement normal
    runApp(PdfToolsApp(initialPdfPath: initialPdfPath));

  } catch (e) {
    // Si la moindre erreur se produit en haut (erreur de chemin, EnvConfig, etc.),
    // runApp est forcé de s'exécuter avec un écran visuel montrant l'erreur !
    debugPrint('ERREUR FATALE AU DÉMARRAGE: $e');
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Text(
              'Erreur fatale empêchant le lancement:\n\n$e',
              style: const TextStyle(color: Colors.red, fontSize: 16, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ));
  }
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
          theme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: Colors.blue.shade800,
            brightness: Brightness.light,
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            colorSchemeSeed: Colors.blue.shade800,
            brightness: Brightness.dark,
          ),
          themeMode: theme.mode,
          home: initialPdfPath != null && initialPdfPath!.toLowerCase().endsWith('.pdf')
              ? PdfViewerScreen(initialPdfPath: initialPdfPath)
              : const HomeScreen(),
        );
      }),
    );
  }
}
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import 'dart:math' as Math;
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart' as connectivity_plus;
import 'package:url_launcher/url_launcher.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';

import 'merge_pdf_screen.dart';
import 'image_to_pdf_screen.dart';
import 'pdf_to_image_screen.dart';
import 'security_screen.dart';
import 'ocr_screen.dart';
import 'rotation_screen.dart';
import 'numbering_screen.dart';
import 'compression_screen.dart';
import 'history_screen.dart';
import 'pdf_viewer_screen.dart';
import 'scanner_screen.dart';
import 'pdf_compare_screen.dart';
import 'about_screen.dart';
import 'pdf_selection_menu.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _showThemeDialog(BuildContext context) {
    final themeProv = Provider.of<ThemeProvider>(context, listen: false);
    ThemeMode selected = themeProv.mode;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setState) {
        return AlertDialog(
          title: const Text('Choix du thème'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<ThemeMode>(
                title: const Text('Système'),
                value: ThemeMode.system,
                groupValue: selected,
                onChanged: (v) async {
                  if (v == null) return;
                  setState(() => selected = v);
                  await themeProv.setMode(v);
                },
              ),
              RadioListTile<ThemeMode>(
                title: const Text('Clair'),
                value: ThemeMode.light,
                groupValue: selected,
                onChanged: (v) async {
                  if (v == null) return;
                  setState(() => selected = v);
                  await themeProv.setMode(v);
                },
              ),
              RadioListTile<ThemeMode>(
                title: const Text('Sombre'),
                value: ThemeMode.dark,
                groupValue: selected,
                onChanged: (v) async {
                  if (v == null) return;
                  setState(() => selected = v);
                  await themeProv.setMode(v);
                },
              ),
            ],
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
        );
      }),
    );
  }

  Future<void> _pickFilesAndCompare(BuildContext context) async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: true,
    );

    if (result != null && result.files.length >= 2) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PdfCompareScreen(
            path1: result.files[0].path!,
            path2: result.files[1].path!,
          ),
        ),
      );
    } else {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Veuillez sélectionner exactement 2 fichiers PDF")),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;

    int crossAxisCount = 2; 
    if (screenWidth > 1200) {
      crossAxisCount = 5;
    } else if (screenWidth > 900) crossAxisCount = 4;
    else if (screenWidth > 600) crossAxisCount = 3;

    return Scaffold(
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary),
              child: const Row(
                children: [
                  Icon(Icons.picture_as_pdf, size: 48, color: Colors.white),
                  SizedBox(width: 16),
                  Text('File Resolve', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('À propos'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (context) => const AboutScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.system_update_alt),
              title: const Text('Mise à jour'),
              onTap: () {
                Navigator.pop(context);
                _checkForUpdates(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.folder),
              title: const Text('Historique'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (context) => const HistoryScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.brightness_6),
              title: const Text('Thème'),
              subtitle: Text(
                Provider.of<ThemeProvider>(context).mode == ThemeMode.light
                    ? 'Clair'
                    : Provider.of<ThemeProvider>(context).mode == ThemeMode.dark
                        ? 'Sombre'
                        : 'Système',
              ),
              onTap: () {
                Navigator.pop(context);
                _showThemeDialog(context);
              },
            ),
          ],
        ),
      ),
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(
            leading: Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
            title: const Text('File Resolve', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
            sliver: SliverGrid(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                crossAxisSpacing: 16.0,
                mainAxisSpacing: 16.0,
                childAspectRatio: screenWidth > 600 ? 1.15 : 1.05,
              ),
              delegate: SliverChildListDelegate([
                AnimatedActionCard('Lecteur', Icons.menu_book, Colors.redAccent, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PdfViewerScreen()))),
                AnimatedActionCard('Comparer', Icons.compare, Colors.deepOrange, () => _pickFilesAndCompare(context)),
                AnimatedActionCard('Fusionner', Icons.library_books, Colors.blue, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const MergePdfScreen()))),
                AnimatedActionCard('Image → PDF', Icons.image, Colors.green, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ImageToPdfScreen()))),
                AnimatedActionCard('PDF → Image', Icons.burst_mode, Colors.orange, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PdfToImageScreen()))),
                AnimatedActionCard('Scanner', Icons.document_scanner, Colors.purple, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ScannerScreen()))),
                AnimatedActionCard('Protéger', Icons.lock, Colors.red, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SecurityScreen()))),
                AnimatedActionCard('OCR (Copier du texte)', Icons.text_format, Colors.indigo, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const OcrScreen()))),
                AnimatedActionCard('Rotation', Icons.rotate_right, Colors.brown, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const RotationScreen()))),
                AnimatedActionCard('Numérotation', Icons.numbers, Colors.deepPurple, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const NumberingScreen()))),
                AnimatedActionCard('Compresser', Icons.compress, Colors.teal, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CompressionScreen()))),
                AnimatedActionCard('Modifier', Icons.edit_document, Colors.blueAccent, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PdfSelectionMenu()))),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  static const String _currentVersion = '1.0.0+1';
  static const String _updateCheckUrl = 'https://nikongng.github.io/filre_resolve/update.json';

  Future<void> _checkForUpdates(BuildContext context) async {
    if (_updateCheckUrl.contains('example.com')) {
      _showAlert(context, 'Mise à jour', 'La vérification des mises à jour n’est pas configurée pour cette application.');
      return;
    }

    final connectivity = await connectivity_plus.Connectivity().checkConnectivity();
    if (connectivity == connectivity_plus.ConnectivityResult.none) {
      _showAlert(context, 'Hors ligne', 'Aucune connexion Internet.');
      return;
    }

    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));

    try {
      final resp = await http.get(Uri.parse(_updateCheckUrl)).timeout(const Duration(seconds: 8));
      Navigator.pop(context);

      if (resp.statusCode != 200) {
        _showAlert(context, 'Erreur', 'Le fichier de mise à jour est introuvable sur GitHub Pages.');
        return;
      }

      final body = resp.body.trim();
      if (body.isEmpty) {
        _showAlert(context, 'Erreur', 'Le fichier update.json est vide.');
        return;
      }

      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) {
        _showAlert(context, 'Erreur', 'Le fichier update.json a un format invalide.');
        return;
      }

      final latest = data['version'] as String?;
      final url = _resolvePlatformDownloadUrl(data);

      if (latest == null || latest.isEmpty) {
        _showAlert(context, 'Erreur', 'Le fichier update.json ne contient pas de version valide.');
        return;
      }

      if (_isVersionGreater(latest, _currentVersion)) {
        _showUpdateAvailable(context, latest, url);
      } else {
        _showAlert(context, 'Mise à jour', 'Votre application est à jour.');
      }
    } catch (e) {
      Navigator.pop(context);
      _showAlert(context, 'Erreur', 'Impossible de vérifier les mises à jour : $e');
    }
  }

  bool _isVersionGreater(String remote, String local) {
    try {
      String rVer = remote.split('+').first;
      String lVer = local.split('+').first;
      final rParts = rVer.split('.').map(int.parse).toList();
      final lParts = lVer.split('.').map(int.parse).toList();
      for (int i = 0; i < Math.max(rParts.length, lParts.length); i++) {
        final r = i < rParts.length ? rParts[i] : 0;
        final l = i < lParts.length ? lParts[i] : 0;
        if (r > l) return true;
        if (r < l) return false;
      }
      return false;
    } catch (_) { return remote != local; }
  }

  void _showAlert(BuildContext context, String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
      ),
    );
  }

  void _showUpdateAvailable(BuildContext context, String latest, String? url) {
    final platformLabel = _getPlatformLabel();
    final downloadLabel = url != null ? 'Télécharger la mise à jour ($platformLabel)' : 'Voir les détails';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mise à jour disponible'),
        content: Text('Version $latest est disponible pour $platformLabel.'),
        actions: [
          if (url != null)
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await launchUrl(Uri.parse(url));
              },
              child: Text(downloadLabel),
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
        ],
      ),
    );
  }

  String _getPlatformLabel() {
    return 'Android / Windows / Web';
  }

  String? _resolvePlatformDownloadUrl(Map<String, dynamic> data) {
    final platforms = data['platforms'];
    if (platforms is Map<String, dynamic>) {
      final platformKey = _getCurrentPlatformKey();
      final platformUrl = platforms[platformKey];
      if (platformUrl is String && platformUrl.isNotEmpty) {
        return platformUrl;
      }
    }

    final fallbackUrl = data['url'];
    return fallbackUrl is String && fallbackUrl.isNotEmpty ? fallbackUrl : null;
  }

  String _getCurrentPlatformKey() {
    if (kIsWeb) {
      return 'web';
    }

    if (defaultTargetPlatform == TargetPlatform.windows) {
      return 'windows';
    }

    return 'android';
  }
}

class AnimatedActionCard extends StatefulWidget {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const AnimatedActionCard(this.title, this.icon, this.color, this.onTap, {super.key});

  @override
  State<AnimatedActionCard> createState() => _AnimatedActionCardState();
}

class _AnimatedActionCardState extends State<AnimatedActionCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedScale(
        scale: _isHovered ? 1.05 : 1.0,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: Card(
          elevation: _isHovered ? 8 : 0,
          shadowColor: widget.color.withValues(alpha: 0.3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: _isHovered ? widget.color : Colors.grey.shade200, 
              width: _isHovered ? 2 : 1.5
            ),
          ),
          color: Theme.of(context).cardColor,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.onTap,
            hoverColor: widget.color.withValues(alpha: 0.05),
            splashColor: widget.color.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(12.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(widget.icon, size: 32, color: widget.color),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w600, 
                      fontSize: 14, 
                      color: _isHovered ? widget.color : (Theme.of(context).textTheme.bodyMedium?.color ?? Colors.black87),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  )
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
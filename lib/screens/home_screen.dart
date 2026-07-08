import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import 'dart:math' as Math;
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart' as connectivity_plus;
import 'package:url_launcher/url_launcher.dart';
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
import 'pdf_compare_screen.dart'; // Import ajouté
import 'about_screen.dart';
import 'pdf_selection_menu.dart'; 

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  /// Fonction pour sélectionner deux fichiers et naviguer vers l'écran de comparaison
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
    return Scaffold(
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
              ),
              child: Row(
                children: [
                  Image.asset('assets/icons/app_icon.png', width: 48, height: 48),
                  const SizedBox(width: 16),
                  Text(
                    'File Resolve',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('À propos'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AboutScreen()),
                );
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
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const HistoryScreen()),
                );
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
                tooltip: 'Menu',
              ),
            ),
            title: Row(
              children: [
                Image(
                  image: AssetImage('assets/icons/app_icon.png'),
                  width: 36,
                  height: 36,
                ),
                const SizedBox(width: 12),
                const Text('File Resolve', style: TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16.0),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16.0,
                mainAxisSpacing: 16.0,
                childAspectRatio: 1.1,
              ),
              delegate: SliverChildListDelegate([
                _buildActionCard(context, 'Lecteur', Icons.menu_book, Colors.redAccent, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PdfViewerScreen()))),
                _buildActionCard(context, 'Comparer', Icons.compare, Colors.deepOrange, 
                    () => _pickFilesAndCompare(context)),
                _buildActionCard(context, 'Fusionner', Icons.library_books, Colors.blue, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const MergePdfScreen()))),
                _buildActionCard(context, 'Image → PDF', Icons.image, Colors.green, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ImageToPdfScreen()))),
                _buildActionCard(context, 'PDF → Image', Icons.burst_mode, Colors.orange, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PdfToImageScreen()))),
                _buildActionCard(context, 'Scanner', Icons.document_scanner, Colors.purple, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ScannerScreen()))),
                _buildActionCard(context, 'Protéger', Icons.lock, Colors.red, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SecurityScreen()))),
                _buildActionCard(context, 'OCR (Copier du texte dans une image)', Icons.text_format, Colors.indigo, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const OcrScreen()))),
                _buildActionCard(context, 'Rotation', Icons.rotate_right, Colors.brown, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const RotationScreen()))),
                _buildActionCard(context, 'Numérotation', Icons.numbers, Colors.deepPurple, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const NumberingScreen()))),
                _buildActionCard(context, 'Compresser', Icons.compress, Colors.teal, 
                    () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CompressionScreen()))),
                             _buildActionCard(
                  context, 
                  'Modifier un fichier pdf', 
                  Icons.edit_document, 
                  Colors.blueAccent, 
                  () => Navigator.push(
                    context, 
                    MaterialPageRoute(builder: (context) => const PdfSelectionMenu())
                  )
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, String title, IconData icon, Color color, VoidCallback onTap) {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600))
          ],
        ),
      ),
    );
  }

  // ---------- Update checking ----------
  static const String _currentVersion = '1.0.0+1';
  // Put a real update JSON URL here. Expected JSON: { "version": "1.0.1+0", "url": "https://.../download" }
  static const String _updateCheckUrl = 'https://example.com/file_resolve_update.json';

  Future<void> _checkForUpdates(BuildContext context) async {
    final connectivity = await connectivity_plus.Connectivity().checkConnectivity();
    if (connectivity == connectivity_plus.ConnectivityResult.none) {
      _showAlert(context, 'Hors ligne', 'Aucune connexion Internet. Impossible de vérifier les mises à jour.');
      return;
    }

    // show loading
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final resp = await http.get(Uri.parse(_updateCheckUrl)).timeout(const Duration(seconds: 6));
      Navigator.pop(context); // close loading
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final latest = data['version'] as String?;
        final url = data['url'] as String?;
        if (latest != null && _isVersionGreater(latest, _currentVersion)) {
          _showUpdateAvailable(context, latest, url);
        } else {
          _showAlert(context, 'Mise à jour', 'Votre application est à jour ($_currentVersion).');
        }
      } else {
        _showAlert(context, 'Erreur', 'Impossible de vérifier les mises à jour (code ${resp.statusCode}).');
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
      // if version numbers equal, compare build number after + if present
      final rBuild = int.tryParse(remote.split('+').length > 1 ? remote.split('+')[1] : '0') ?? 0;
      final lBuild = int.tryParse(local.split('+').length > 1 ? local.split('+')[1] : '0') ?? 0;
      return rBuild > lBuild;
    } catch (_) {
      return remote != local;
    }
  }

  void _showAlert(BuildContext context, String title, String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
        ],
      ),
    );
  }

  void _showUpdateAvailable(BuildContext context, String latest, String? url) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mise à jour disponible'),
        content: Text('Version $latest est disponible. Voulez-vous la télécharger ?'),
        actions: [
          if (url != null)
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                final uri = Uri.parse(url);
                if (!await launchUrl(uri)) {
                  _showAlert(context, 'Erreur', 'Impossible d\'ouvrir le lien de téléchargement.');
                }
              },
              child: const Text('Télécharger'),
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
        ],
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'merge_pdf_screen.dart';
import 'image_to_pdf_screen.dart';
import 'pdf_to_image_screen.dart';
import 'security_screen.dart';
import 'ocr_screen.dart';
import 'rotation_screen.dart';
import 'numbering_screen.dart';
import 'compression_screen.dart'; // Import ajouté
import 'history_screen.dart'; // Import pour la BDD ajouté
import 'scanner_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const SliverAppBar.large(title: Text('PDF Tools', style: TextStyle(fontWeight: FontWeight.bold))),
          SliverPadding(
            padding: const EdgeInsets.all(16.0),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, crossAxisSpacing: 16.0, mainAxisSpacing: 16.0, childAspectRatio: 1.1,
              ),
              delegate: SliverChildListDelegate([
                _buildActionCard(context, 'Fusionner', Icons.library_books, Colors.blue, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const MergePdfScreen()))),
                _buildActionCard(context, 'Image → PDF', Icons.image, Colors.green, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ImageToPdfScreen()))),
                _buildActionCard(context, 'PDF → Image', Icons.burst_mode, Colors.orange, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PdfToImageScreen()))),
                _buildActionCard(context, 'Scanner', Icons.document_scanner, Colors.purple, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ScannerScreen()))),
                _buildActionCard(context, 'Protéger', Icons.lock, Colors.red, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const SecurityScreen()))),
                _buildActionCard(context, 'OCR', Icons.text_format, Colors.indigo, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const OcrScreen()))),
                _buildActionCard(context, 'Rotation', Icons.rotate_right, Colors.brown, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const RotationScreen()))),
                _buildActionCard(context, 'Numérotation', Icons.numbers, Colors.deepPurple, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const NumberingScreen()))),
                _buildActionCard(context, 'Compresser', Icons.compress, Colors.teal, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CompressionScreen()))), // Ajouté
                _buildActionCard(context, 'Mes Fichiers', Icons.folder, Colors.blueGrey, () => Navigator.push(context, MaterialPageRoute(builder: (context) => const HistoryScreen()))),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, String title, IconData icon, Color color, VoidCallback onTap) {
    return Card(
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 40, color: color), const SizedBox(height: 8), Text(title)])),
    );
  }
}
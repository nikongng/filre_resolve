import 'package:flutter/material.dart';
import 'edit_pdf_screen.dart';
import 'ocr_pdf_screen.dart'; // Assurez-vous que ce fichier existe

class PdfSelectionMenu extends StatelessWidget {
  const PdfSelectionMenu({super.key});

  void _navigateTo(BuildContext context, String type) {
    if (type == 'native') {
      Navigator.push(
        context, 
        MaterialPageRoute(builder: (context) => const EditPdfScreen()),
      );
    } else {
      // Navigation vers l'écran dédié à l'OCR
      Navigator.push(
        context, 
        MaterialPageRoute(builder: (context) => const OcrPdfScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choisir le mode d\'édition')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Comment souhaitez-vous éditer ce PDF ?', 
              style: TextStyle(fontSize: 18)
            ),
            const SizedBox(height: 30),
            _buildOptionCard(
              context,
              'PDF Standard (Natif)',
              'Modifiez directement votre pdf sans le convertir en word.',
              Icons.edit_document,
              () => _navigateTo(context, 'native'),
            ),
            const SizedBox(height: 20),
            _buildOptionCard(
              context,
              'PDF Scanné ',
              'Modifiez directement votre pdf scanné gratuitement.',
              Icons.camera_alt,
              () => _navigateTo(context, 'scanned'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionCard(
    BuildContext context, 
    String title, 
    String subtitle, 
    IconData icon, 
    VoidCallback onTap
  ) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: ListTile(
        leading: Icon(icon, size: 40, color: Theme.of(context).primaryColor),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        onTap: onTap,
      ),
    );
  }
}
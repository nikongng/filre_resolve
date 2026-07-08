import 'dart:io';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

/// Un écran permettant d'afficher deux fichiers PDF côte à côte pour comparaison.
class PdfCompareScreen extends StatefulWidget {
  final String path1;
  final String path2;

  const PdfCompareScreen({
    super.key,
    required this.path1,
    required this.path2,
  });

  @override
  State<PdfCompareScreen> createState() => _PdfCompareScreenState();
}

class _PdfCompareScreenState extends State<PdfCompareScreen> {
  final PdfViewerController _controller1 = PdfViewerController();
  final PdfViewerController _controller2 = PdfViewerController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Comparaison de Documents"),
        actions: [
          IconButton(
            icon: const Icon(Icons.sync),
            tooltip: "Synchroniser le défilement",
            onPressed: () {
              // Optionnel : implémenter la logique de scroll synchronisé
            },
          ),
        ],
      ),
      body: Row(
        children: [
          _buildPdfPanel(widget.path1, _controller1, "Document A"),
          const VerticalDivider(width: 1, thickness: 1, color: Colors.grey),
          _buildPdfPanel(widget.path2, _controller2, "Document B"),
        ],
      ),
    );
  }

  /// Construit un panneau de visualisation PDF avec un titre
  Widget _buildPdfPanel(String path, PdfViewerController controller, String label) {
    return Expanded(
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(8.0),
            color: Colors.grey[200],
            width: double.infinity,
            child: Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: SfPdfViewer.file(
              File(path),
              controller: controller,
            ),
          ),
        ],
      ),
    );
  }
}
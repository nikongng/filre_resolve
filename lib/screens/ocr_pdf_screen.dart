import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/ocr_pdf_service.dart';

class OcrPdfScreen extends StatefulWidget {
  const OcrPdfScreen({super.key});

  @override
  State<OcrPdfScreen> createState() => _OcrPdfScreenState();
}

class _OcrPdfScreenState extends State<OcrPdfScreen> {
  String? _selectedPdfPath;
  String _extractedText = "";
  bool _isProcessing = false;
  final OcrPdfService _service = OcrPdfService();

  Future<void> _pickPdf() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result != null && mounted) {
      setState(() => _selectedPdfPath = result.files.single.path);
    }
  }

  Future<void> _processOcr() async {
    if (_selectedPdfPath == null) return;
    setState(() => _isProcessing = true);
    
    final text = await _service.extractTextFromPdf(_selectedPdfPath!);
    if (!mounted) return;
    setState(() {
      _extractedText = text;
      _isProcessing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OCR PDF Complet')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: ListTile(
              title: Text(_selectedPdfPath ?? 'Sélectionner un PDF'),
              trailing: IconButton(onPressed: _pickPdf, icon: const Icon(Icons.picture_as_pdf)),
              ),
            ),
            if (_selectedPdfPath != null)
              FilledButton(
                onPressed: _isProcessing ? null : _processOcr,
                child: Text(_isProcessing ? 'Analyse en cours...' : 'Extraire le texte'),
              ),
            const SizedBox(height: 20),
            Expanded(
              child: SingleChildScrollView(
                child: SelectableText(_extractedText.isEmpty ? 'Aucun texte extrait' : _extractedText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

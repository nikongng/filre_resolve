import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/pdf_to_image_service.dart';

class PdfToImageScreen extends StatefulWidget {
  const PdfToImageScreen({super.key});

  @override
  State<PdfToImageScreen> createState() => _PdfToImageScreenState();
}

class _PdfToImageScreenState extends State<PdfToImageScreen> {
  String? _selectedPdfPath;
  List<String> _imagePaths = [];
  bool _isProcessing = false;
  final PdfToImageService _service = PdfToImageService();

  Future<void> _pickPdf() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null && result.files.single.path != null && mounted) {
      setState(() {
        _selectedPdfPath = result.files.single.path;
        _imagePaths.clear();
      });
    }
  }

  Future<void> _convert() async {
    if (_selectedPdfPath == null) return;
    
    setState(() => _isProcessing = true);
    
    final paths = await _service.convertPdfToImages(_selectedPdfPath!);
    if (!mounted) return;
    setState(() {
      _imagePaths = paths;
      _isProcessing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('PDF vers Images')),
      body: Column(
        children: [
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: ListTile(
              title: Text(_selectedPdfPath != null ? 'Fichier : ${_selectedPdfPath!.split('/').last}' : 'Aucun fichier sélectionné'),
              trailing: IconButton(onPressed: _pickPdf, icon: const Icon(Icons.file_upload)),
            ),
          ),
          if (_selectedPdfPath != null)
            FilledButton(
              onPressed: _isProcessing ? null : _convert,
              child: Text(_isProcessing ? 'Conversion...' : 'Convertir en images'),
            ),
          
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(8),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2),
              itemCount: _imagePaths.length,
              itemBuilder: (context, index) => Card(
                child: Image.file(File(_imagePaths[index])),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/ocr_service.dart';

class OcrScreen extends StatefulWidget {
  const OcrScreen({super.key});

  @override
  State<OcrScreen> createState() => _OcrScreenState();
}

class _OcrScreenState extends State<OcrScreen> {
  final OcrService _ocrService = OcrService();
  String? _imagePath;
  String _extractedText = "";
  bool _isProcessing = false;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null && mounted) {
      setState(() {
        _imagePath = pickedFile.path;
        _isProcessing = true;
      });
      
      final text = await _ocrService.extractText(pickedFile.path);
      if (!mounted) return;
      setState(() {
        _extractedText = text ?? "Aucun texte détecté";
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('OCR - Extraire Texte')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  if (_imagePath != null)
                    Image.file(File(_imagePath!), height: 200),
                  const SizedBox(height: 20),
                  _isProcessing
                      ? const CircularProgressIndicator()
                      : SelectableText(_extractedText.isEmpty 
                          ? 'Sélectionnez une image pour extraire le texte' 
                          : _extractedText),
                ],
              ),
            ),
          ),
          FilledButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.text_fields),
            label: const Text('Sélectionner une image'),
          ),
          if (_extractedText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextButton.icon(
                onPressed: () => Clipboard.setData(ClipboardData(text: _extractedText)),
                icon: const Icon(Icons.copy),
                label: const Text('Copier le texte'),
              ),
            ),
        ],
      ),
    );
  }
}

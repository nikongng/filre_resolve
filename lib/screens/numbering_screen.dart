import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/numbering_service.dart';

class NumberingScreen extends StatefulWidget {
  const NumberingScreen({super.key});

  @override
  State<NumberingScreen> createState() => _NumberingScreenState();
}

class _NumberingScreenState extends State<NumberingScreen> {
  String? _selectedFilePath;
  bool _isProcessing = false;
  final NumberingService _service = NumberingService();

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom, 
      allowedExtensions: ['pdf']
    );
    if (result != null) setState(() => _selectedFilePath = result.files.single.path);
  }

  Future<void> _processNumbering() async {
    if (_selectedFilePath == null) return;
    setState(() => _isProcessing = true);
    
    final path = await _service.addPageNumbers(_selectedFilePath!);
    
    setState(() => _isProcessing = false);
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(path != null ? 'PDF numéroté : ${path.split('/').last}' : 'Erreur'),
      backgroundColor: path != null ? Colors.green : Colors.red,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Numéroter les pages')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            ListTile(
              title: Text(_selectedFilePath ?? 'Sélectionner un PDF'),
              trailing: IconButton(onPressed: _pickFile, icon: const Icon(Icons.picture_as_pdf)),
            ),
            const SizedBox(height: 20),
            if (_selectedFilePath != null)
              FilledButton(
                onPressed: _isProcessing ? null : _processNumbering,
                child: const Text('Ajouter la numérotation'),
              ),
            if (_isProcessing) const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }
}
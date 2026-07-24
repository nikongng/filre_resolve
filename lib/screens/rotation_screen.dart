import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/rotation_service.dart';

class RotationScreen extends StatefulWidget {
  const RotationScreen({super.key});

  @override
  State<RotationScreen> createState() => _RotationScreenState();
}

class _RotationScreenState extends State<RotationScreen> {
  String? _selectedFilePath;
  bool _isProcessing = false;
  final RotationService _service = RotationService();

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']);
    if (result != null && mounted) setState(() => _selectedFilePath = result.files.single.path);
  }

  Future<void> _rotate(int angle) async {
    if (_selectedFilePath == null) return;
    setState(() => _isProcessing = true);
    
    final path = await _service.rotatePdf(_selectedFilePath!, angle);
    
    if (!mounted) return;
    setState(() => _isProcessing = false);
    
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(path != null ? 'PDF pivoté avec succès !' : 'Erreur'),
      backgroundColor: path != null ? Colors.green : Colors.red,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rotation PDF')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: ListTile(
                title: Text(_selectedFilePath ?? 'Sélectionner un PDF'),
                trailing: IconButton(onPressed: _pickFile, icon: const Icon(Icons.picture_as_pdf)),
              ),
            ),
            const SizedBox(height: 20),
            if (_selectedFilePath != null) ...[
              const Text('Choisir la rotation :'),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildRotateButton(90, Icons.rotate_90_degrees_ccw),
                  _buildRotateButton(180, Icons.rotate_right),
                  _buildRotateButton(270, Icons.rotate_90_degrees_cw),
                ],
              ),
            ],
            if (_isProcessing) const Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }

  Widget _buildRotateButton(int angle, IconData icon) {
    return FilledButton.tonal(
      onPressed: _isProcessing ? null : () => _rotate(angle),
      child: Icon(icon),
    );
  }
}

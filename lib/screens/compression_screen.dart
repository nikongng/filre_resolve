import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../services/compression_service.dart';

class CompressionScreen extends StatefulWidget {
  const CompressionScreen({super.key});
  @override
  State<CompressionScreen> createState() => _CompressionScreenState();
}

class _CompressionScreenState extends State<CompressionScreen> {
  String? _selectedFilePath;
  String? _compressedFilePath;
  int _originalSize = 0;
  int _compressedSize = 0;

  bool _isProcessing = false;
  final CompressionService _service = CompressionService();

  // Fonction utilitaire pour afficher la taille en Ko ou Mo
  String _formatSize(int bytes) {
    if (bytes == 0) return '0 B';
    final double kb = bytes / 1024;
    if (kb > 1024) {
      return '${(kb / 1024).toStringAsFixed(2)} Mo';
    }
    return '${kb.toStringAsFixed(2)} Ko';
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result == null) return;

    final platformFile = result.files.single;
    String? selectedPath = platformFile.path;

    if (selectedPath == null && platformFile.bytes != null) {
      final tempDir = await getTemporaryDirectory();
      final tempFile = File(p.join(tempDir.path, platformFile.name));
      await tempFile.writeAsBytes(platformFile.bytes!);
      selectedPath = tempFile.path;
    }

    if (selectedPath != null) {
      final file = File(selectedPath);
      final size = await file.length();
      if (!mounted) return;
      setState(() {
        _selectedFilePath = selectedPath;
        _originalSize = size;
        _compressedFilePath = null;
        _compressedSize = 0;
      });
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Impossible d’obtenir le chemin du fichier sélectionné.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _compress() async {
    if (_selectedFilePath == null) return;

    setState(() => _isProcessing = true);

    final path = await _service.compressPdf(_selectedFilePath!);

    if (path != null) {
      final compressedFile = File(path);
      final newSize = await compressedFile.length();
      if (!mounted) return;
      setState(() {
        _compressedFilePath = path;
        _compressedSize = newSize;
      });
    }

    if (!mounted) return;
    setState(() => _isProcessing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          path != null ? 'Compression terminée !' : 'Erreur de compression',
        ),
        backgroundColor: path != null ? Colors.green : Colors.red,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Compresser PDF')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: ListTile(
              title: Text(
                _selectedFilePath != null
                    ? path.basename(_selectedFilePath!)
                    : 'Sélectionner un PDF',
              ),
              subtitle: _originalSize > 0
                  ? Text('Taille : ${_formatSize(_originalSize)}')
                  : const Text('Aucun fichier sélectionné'),
              trailing: IconButton(
                onPressed: _pickFile,
                icon: const Icon(Icons.folder_open),
              ),
              onTap: _pickFile,
              tileColor: Theme.of(context).colorScheme.surfaceContainer,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _pickFile,
              icon: const Icon(Icons.upload_file),
              label: const Text('Choisir un PDF'),
            ),
            const SizedBox(height: 20),

            if (_selectedFilePath != null)
              FilledButton.icon(
                onPressed: _isProcessing ? null : _compress,
                icon: _isProcessing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.compress),
                label: Text(
                  _isProcessing
                      ? 'Compression en cours...'
                      : 'Compresser le fichier',
                ),
              ),

            const SizedBox(height: 20),

            if (_compressedFilePath != null)
              Card(
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 48,
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'PDF réduit avec succès !',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Column(
                            children: [
                              const Text(
                                'Avant',
                                style: TextStyle(color: Colors.grey),
                              ),
                              Text(
                                _formatSize(_originalSize),
                                style: const TextStyle(fontSize: 18),
                              ),
                            ],
                          ),
                          const Icon(Icons.arrow_forward),
                          Column(
                            children: [
                              const Text(
                                'Après',
                                style: TextStyle(color: Colors.grey),
                              ),
                              Text(
                                _formatSize(_compressedSize),
                                style: const TextStyle(
                                  fontSize: 18,
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

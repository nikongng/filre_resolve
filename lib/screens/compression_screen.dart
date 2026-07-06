import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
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
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom, 
      allowedExtensions: ['pdf']
    );
    
    if (result != null && result.files.single.path != null) {
      final file = File(result.files.single.path!);
      final size = await file.length();
      
      setState(() {
        _selectedFilePath = file.path;
        _originalSize = size;
        _compressedFilePath = null; // Réinitialise l'état précédent
        _compressedSize = 0;
      });
    }
  }

  Future<void> _compress() async {
    if (_selectedFilePath == null) return;
    
    setState(() => _isProcessing = true);
    
    final path = await _service.compressPdf(_selectedFilePath!);
    
    if (path != null) {
      final compressedFile = File(path);
      final newSize = await compressedFile.length();
      setState(() {
        _compressedFilePath = path;
        _compressedSize = newSize;
      });
    }
    
    setState(() => _isProcessing = false);
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(path != null ? 'Compression terminée !' : 'Erreur de compression'),
      backgroundColor: path != null ? Colors.green : Colors.red,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Compresser PDF')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            ListTile(
              title: Text(_selectedFilePath?.split('/').last ?? 'Sélectionner un PDF'),
              subtitle: _originalSize > 0 ? Text('Taille : ${_formatSize(_originalSize)}') : null,
              trailing: IconButton(
                onPressed: _pickFile, 
                icon: const Icon(Icons.picture_as_pdf)
              ),
              tileColor: Theme.of(context).colorScheme.surfaceContainer,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            const SizedBox(height: 20),
            
            if (_selectedFilePath != null)
              FilledButton.icon(
                onPressed: _isProcessing ? null : _compress,
                icon: _isProcessing 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.compress),
                label: Text(_isProcessing ? 'Compression en cours...' : 'Compresser le fichier'),
              ),
              
            const SizedBox(height: 20),
            
            if (_compressedFilePath != null)
              Card(
                color: Colors.green.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    children: [
                      const Icon(Icons.check_circle, color: Colors.green, size: 48),
                      const SizedBox(height: 10),
                      const Text('PDF réduit avec succès !', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          Column(
                            children: [
                              const Text('Avant', style: TextStyle(color: Colors.grey)),
                              Text(_formatSize(_originalSize), style: const TextStyle(fontSize: 18)),
                            ],
                          ),
                          const Icon(Icons.arrow_forward),
                          Column(
                            children: [
                              const Text('Après', style: TextStyle(color: Colors.grey)),
                              Text(
                                _formatSize(_compressedSize), 
                                style: const TextStyle(fontSize: 18, color: Colors.green, fontWeight: FontWeight.bold)
                              ),
                            ],
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              )
          ],
        ),
      ),
    );
  }
}
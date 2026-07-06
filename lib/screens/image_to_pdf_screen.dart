import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/image_service.dart';

class ImageToPdfScreen extends StatefulWidget {
  const ImageToPdfScreen({super.key});

  @override
  State<ImageToPdfScreen> createState() => _ImageToPdfScreenState();
}

class _ImageToPdfScreenState extends State<ImageToPdfScreen> {
  // Liste des images sélectionnées par l'utilisateur
  final List<XFile> _selectedImages = [];
  bool _isProcessing = false;
  String _selectedFormat = 'A4'; // Par défaut
  
  final ImagePicker _picker = ImagePicker();
  final ImageService _imageService = ImageService();

  Future<void> _pickImages() async {
    final List<XFile> pickedFiles = await _picker.pickMultiImage(
      imageQuality: 85, // Légère compression pour optimiser la mémoire
    );

    if (pickedFiles.isNotEmpty) {
      setState(() {
        _selectedImages.addAll(pickedFiles);
      });
    }
  }

  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  void _reorderImages(int oldIndex, int newIndex) {
    setState(() {
      if (oldIndex < newIndex) {
        newIndex -= 1;
      }
      final XFile item = _selectedImages.removeAt(oldIndex);
      _selectedImages.insert(newIndex, item);
    });
  }

  Future<void> _createPdf() async {
    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez sélectionner au moins une image.')),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    // Extraction des chemins
    final List<String> paths = _selectedImages.map((f) => f.path).toList();
    final bool isA4 = _selectedFormat == 'A4';

    // Appel au service
    final String? outputPath = await _imageService.convertImagesToPdf(
      paths, 
      isA4: isA4
    );

    setState(() {
      _isProcessing = false;
    });

    if (!mounted) return;

    if (outputPath != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Succès ! PDF créé dans :\n$outputPath'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 4),
        ),
      );
      setState(() {
        _selectedImages.clear(); // Réinitialisation après succès
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Erreur lors de la création du PDF.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Images en PDF'),
        actions: [
          // Bouton pour sélectionner rapidement le format
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedFormat,
                icon: const Icon(Icons.arrow_drop_down),
                items: ['A4', 'Lettre'].map((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text('Format $value'),
                  );
                }).toList(),
                onChanged: (newValue) {
                  if (newValue != null) {
                    setState(() {
                      _selectedFormat = newValue;
                    });
                  }
                },
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: InkWell(
              onTap: _pickImages,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer.withValues(alpha: 0.4),
                  border: Border.all(color: colorScheme.secondary, width: 2),
                  borderRadius: BorderRadius.circular(16),
                  // Effet de pointillé simulé en UI simple via bordure pleine
                ),
                child: Column(
                  children: [
                    Icon(Icons.add_photo_alternate, size: 48, color: colorScheme.secondary),
                    const SizedBox(height: 8),
                    Text(
                      'Sélectionner des images',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Expanded(
            child: _selectedImages.isEmpty
                ? const Center(child: Text('Aucune image sélectionnée'))
                : ReorderableListView.builder(
                    itemCount: _selectedImages.length,
                    onReorder: _reorderImages,
                    itemBuilder: (context, index) {
                      final image = _selectedImages[index];
                      
                      return Card(
                        key: ValueKey(image.path),
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        elevation: 1,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          leading: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.drag_indicator, color: Colors.grey),
                              const SizedBox(width: 8),
                              // Miniature de l'image
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(
                                  File(image.path),
                                  width: 50,
                                  height: 50,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ],
                          ),
                          title: Text(
                            image.name, 
                            maxLines: 1, 
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                            onPressed: () => _removeImage(index),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: _isProcessing ? null : _createPdf,
                  icon: _isProcessing 
                      ? const SizedBox(
                          width: 24, height: 24, 
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                        )
                      : const Icon(Icons.picture_as_pdf),
                  label: Text(
                    _isProcessing ? 'Création en cours...' : 'Créer le PDF',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
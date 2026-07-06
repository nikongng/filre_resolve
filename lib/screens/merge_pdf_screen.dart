import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../services/pdf_service.dart';

class MergePdfScreen extends StatefulWidget {
  const MergePdfScreen({super.key});

  @override
  State<MergePdfScreen> createState() => _MergePdfScreenState();
}

class _MergePdfScreenState extends State<MergePdfScreen> {
  final List<PlatformFile> _selectedFiles = [];
  bool _isProcessing = false;
  final PdfService _pdfService = PdfService();

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: true,
    );

    if (result != null) {
      setState(() {
        // Ajoute les nouveaux fichiers à la liste existante
        _selectedFiles.addAll(result.files);
      });
    }
  }

  void _removeFile(int index) {
    setState(() {
      _selectedFiles.removeAt(index);
    });
  }

  void _reorderFiles(int oldIndex, int newIndex) {
    setState(() {
      if (oldIndex < newIndex) {
        newIndex -= 1;
      }
      final PlatformFile item = _selectedFiles.removeAt(oldIndex);
      _selectedFiles.insert(newIndex, item);
    });
  }

  Future<void> _mergeFiles() async {
    if (_selectedFiles.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez sélectionner au moins 2 PDF.')),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    // Récupération des chemins (paths) non nuls
    final List<String> paths = _selectedFiles
        .where((f) => f.path != null)
        .map((f) => f.path!)
        .toList();

    final String? outputPath = await _pdfService.mergePdfs(paths);

    setState(() {
      _isProcessing = false;
    });

    if (!mounted) return;

    if (outputPath != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Succès ! Enregistré dans : \n$outputPath'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 4),
        ),
      );
      // Vider la liste après le succès
      setState(() {
        _selectedFiles.clear();
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Erreur lors de la fusion des fichiers.'),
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
        title: const Text('Fusionner PDF'),
      ),
      body: Column(
        children: [
          // Zone de sélection de fichiers
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: InkWell(
              onTap: _pickFiles,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer.withValues(alpha: 0.4),
                  border: Border.all(color: colorScheme.primary, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(Icons.add_circle_outline, size: 48, color: colorScheme.primary),
                    const SizedBox(height: 8),
                    Text(
                      'Ajouter des PDF',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Liste réordonnable des fichiers sélectionnés
          Expanded(
            child: _selectedFiles.isEmpty
                ? const Center(child: Text('Aucun fichier sélectionné'))
                : ReorderableListView.builder(
                    itemCount: _selectedFiles.length,
                    onReorder: _reorderFiles,
                    itemBuilder: (context, index) {
                      final file = _selectedFiles[index];
                      // Formatage simple de la taille du fichier
                      final kb = file.size / 1024;
                      final sizeStr = kb > 1024 
                          ? '${(kb / 1024).toStringAsFixed(2)} MB' 
                          : '${kb.toStringAsFixed(0)} KB';

                      return Card(
                        key: ValueKey(file.path ?? file.name),
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        elevation: 1,
                        child: ListTile(
                          leading: const Icon(Icons.drag_indicator, color: Colors.grey),
                          title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: Text(sizeStr),
                          trailing: IconButton(
                            icon: const Icon(Icons.close, color: Colors.redAccent),
                            onPressed: () => _removeFile(index),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Bouton d'action en bas
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton.icon(
                  onPressed: _isProcessing ? null : _mergeFiles,
                  icon: _isProcessing 
                      ? const SizedBox(
                          width: 24, height: 24, 
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                        )
                      : const Icon(Icons.merge_type),
                  label: Text(
                    _isProcessing ? 'Fusion en cours...' : 'Fusionner les PDF',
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
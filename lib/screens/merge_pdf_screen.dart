import 'dart:io';
import 'dart:typed_data';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../models/pdf_merge_page.dart';
import '../models/history_item.dart';
import '../database/db_helper.dart';
import '../services/pdf_file_guard.dart';
import '../services/pdf_service.dart';
import 'pdf_viewer_screen.dart';

class MergePdfScreen extends StatefulWidget {
  const MergePdfScreen({super.key});

  @override
  State<MergePdfScreen> createState() => _MergePdfScreenState();
}

class _MergePdfScreenState extends State<MergePdfScreen> {
  final List<PlatformFile> _selectedFiles = [];
  final List<PdfMergePage> _pages = [];
  final PdfService _pdfService = PdfService();
  final PdfViewerController _previewController = PdfViewerController();

  bool _isProcessing = false;
  bool _isDragging = false;
  bool _isHovering = false;
  bool _isLoadingPages = false;
  int _selectedPageIndex = 0;
  Future<Uint8List>? _previewFuture;
  late Future<List<HistoryItem>> _recentMergesFuture;

  @override
  void initState() {
    super.initState();
    _recentMergesFuture = _loadRecentMerges();
  }

  Future<List<HistoryItem>> _loadRecentMerges() async {
    final history = await DatabaseHelper.instance.getAllHistory();
    final recent = <HistoryItem>[];
    for (final item in history) {
      if (item.operation != 'Fusion PDF' ||
          !item.path.toLowerCase().endsWith('.pdf') ||
          !await File(item.path).exists()) {
        continue;
      }
      recent.add(item);
      if (recent.length == 5) break;
    }
    return recent;
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      allowMultiple: true,
    );
    if (result != null) await _addFiles(result.files);
  }

  Future<void> _addFiles(List<PlatformFile> files) async {
    final newFiles = files.where((file) {
      return file.path != null &&
          file.path!.toLowerCase().endsWith('.pdf') &&
          !_selectedFiles.any((item) => item.path == file.path);
    }).toList();
    if (newFiles.isEmpty || !mounted) return;

    setState(() => _isLoadingPages = true);
    final newPages = <PdfMergePage>[];
    try {
      for (final file in newFiles) {
        final path = file.path!;
        await PdfFileGuard.ensureReadable(path);
        final document = PdfDocument(
          inputBytes: await File(path).readAsBytes(),
        );
        final count = document.pages.count;
        document.dispose();
        _selectedFiles.add(file);
        for (var page = 1; page <= count; page++) {
          newPages.add(PdfMergePage(path: path, pageNumber: page));
        }
      }
      if (!mounted) return;
      setState(() {
        _pages.addAll(newPages);
        _isLoadingPages = false;
        if (_pages.isNotEmpty) {
          _selectedPageIndex = _selectedPageIndex.clamp(0, _pages.length - 1);
        }
      });
      _refreshPreview();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingPages = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible de charger les pages : $e')),
      );
    }
  }

  void _removePage(int index) {
    setState(() {
      _pages.removeAt(index);
      if (_pages.isEmpty) {
        _selectedPageIndex = 0;
      } else {
        _selectedPageIndex = _selectedPageIndex.clamp(0, _pages.length - 1);
      }
    });
    _refreshPreview();
  }

  void _duplicatePage(int index) {
    setState(() {
      _pages.insert(index + 1, _pages[index]);
      _selectedPageIndex = index + 1;
    });
    _refreshPreview();
  }

  void _rotatePage(int index) {
    final page = _pages[index];
    setState(() {
      _pages[index] = page.copyWith(rotation: (page.rotation + 90) % 360);
      _selectedPageIndex = index;
    });
    _refreshPreview();
  }

  void _reorderPages(int oldIndex, int newIndex) {
    setState(() {
      if (oldIndex < newIndex) newIndex -= 1;
      final page = _pages.removeAt(oldIndex);
      _pages.insert(newIndex, page);
      _selectedPageIndex = newIndex;
    });
    _refreshPreview();
  }

  void _selectPage(int index) {
    setState(() => _selectedPageIndex = index);
    _refreshPreview();
  }

  void _refreshPreview() {
    if (_pages.isEmpty) {
      _previewFuture = null;
      return;
    }
    final index = _selectedPageIndex.clamp(0, _pages.length - 1);
    _previewFuture = _createPagePreview(_pages[index]);
  }

  Future<Uint8List> _createPagePreview(PdfMergePage entry) async {
    await PdfFileGuard.ensureReadable(entry.path);
    final sourceDocument = PdfDocument(
      inputBytes: await File(entry.path).readAsBytes(),
    );
    final previewDocument = PdfDocument();
    try {
      final sourcePage = sourceDocument.pages[entry.pageNumber - 1];
      final rotation = (sourcePage.rotation.index * 90 + entry.rotation) % 360;
      final pageRotation = switch (rotation) {
        90 => PdfPageRotateAngle.rotateAngle90,
        180 => PdfPageRotateAngle.rotateAngle180,
        270 => PdfPageRotateAngle.rotateAngle270,
        _ => PdfPageRotateAngle.rotateAngle0,
      };
      final section = previewDocument.sections!.add();
      final settings = PdfPageSettings(sourcePage.size);
      settings.rotate = pageRotation;
      section.pageSettings = settings;
      final previewPage = section.pages.add();
      previewPage.graphics.drawPdfTemplate(
        sourcePage.createTemplate(),
        const Offset(0, 0),
      );
      return Uint8List.fromList(await previewDocument.save());
    } finally {
      previewDocument.dispose();
      sourceDocument.dispose();
    }
  }

  Future<void> _mergeFiles() async {
    if (_pages.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoutez au moins 2 pages PDF.')),
      );
      return;
    }

    setState(() => _isProcessing = true);
    final outputPath = await _pdfService.mergePdfPages(_pages);
    if (!mounted) return;
    setState(() => _isProcessing = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          outputPath == null
              ? 'Erreur lors de la fusion des pages.'
              : 'Fusion terminée :\n$outputPath',
        ),
        backgroundColor: outputPath == null ? Colors.red : Colors.green,
        duration: const Duration(seconds: 4),
      ),
    );
    if (outputPath != null) {
      _recentMergesFuture = _loadRecentMerges();
      setState(() {
        _selectedFiles.clear();
        _pages.clear();
        _selectedPageIndex = 0;
      });
    }
  }

  PlatformFile _platformFileFromPath(String path) {
    final file = File(path);
    return PlatformFile(
      name: path.split(RegExp(r'[\\/]')).last,
      path: path,
      size: file.existsSync() ? file.lengthSync() : 0,
    );
  }

  Widget _addCard(ColorScheme colors, {bool large = false}) {
    final active = _isDragging || _isHovering;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovering = true),
        onExit: (_) => setState(() => _isHovering = false),
        child: InkWell(
          onTap: _pickFiles,
          borderRadius: BorderRadius.circular(8),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: double.infinity,
            constraints: BoxConstraints(minHeight: large ? 520 : 280),
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: active ? colors.primaryContainer : colors.surface,
              border: Border.all(
                color: active ? colors.primary : colors.outlineVariant,
                width: active ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  duration: const Duration(milliseconds: 200),
                  scale: _isDragging ? 1.2 : (_isHovering ? 1.08 : 1),
                  child: SizedBox(
                    width: 70,
                    height: 62,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(
                          _isDragging
                              ? Icons.file_download_outlined
                              : Icons.picture_as_pdf_outlined,
                          size: 52,
                          color: colors.primary,
                        ),
                        if (!_isDragging)
                          Positioned(
                            right: 2,
                            bottom: 1,
                            child: Icon(
                              Icons.description_outlined,
                              size: 27,
                              color: colors.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  _isDragging ? 'Déposez vos PDF ici' : 'Combiner des fichiers',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Glissez-déposez des PDF pour les fusionner en un seul fichier.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _pickFiles,
                  style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  child: const Text('Séléctionner des fichiers'),
                ),
                const SizedBox(height: 8),
                Text(
                  'Vous pourrez ensuite réorganiser les pages.',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pageTile(BuildContext context, int index) {
    final page = _pages[index];
    final name = page.path.split(RegExp(r'[\\/]')).last;
    final selected = index == _selectedPageIndex;
    return Card(
      key: ValueKey('${page.path}:${page.pageNumber}:$index'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: selected
          ? Theme.of(context).colorScheme.primaryContainer
          : null,
      child: ListTile(
        onTap: () => _selectPage(index),
        leading: CircleAvatar(child: Text('${index + 1}')),
        title: Text('Page ${page.pageNumber} · $name', maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(page.rotation == 0 ? 'Orientation originale' : 'Rotation : ${page.rotation}°'),
        trailing: Wrap(
          spacing: 0,
          children: [
            IconButton(icon: const Icon(Icons.keyboard_arrow_up), onPressed: index == 0 ? null : () => _reorderPages(index, index - 1)),
            IconButton(icon: const Icon(Icons.keyboard_arrow_down), onPressed: index == _pages.length - 1 ? null : () => _reorderPages(index, index + 2)),
            IconButton(icon: const Icon(Icons.copy_outlined), tooltip: 'Dupliquer', onPressed: () => _duplicatePage(index)),
            IconButton(icon: const Icon(Icons.rotate_right), tooltip: 'Faire pivoter', onPressed: () => _rotatePage(index)),
            IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), tooltip: 'Supprimer', onPressed: () => _removePage(index)),
          ],
        ),
      ),
    );
  }

  Widget _emptyImportView(ColorScheme colors) {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: _addCard(colors, large: true),
              ),
            ),
          ),
        ),
        _recentMergesSection(colors),
      ],
    );
  }

  Widget _recentMergesSection(ColorScheme colors) {
    return FutureBuilder<List<HistoryItem>>(
      future: _recentMergesFuture,
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <HistoryItem>[];
        if (items.isEmpty) return const SizedBox.shrink();
        return Container(
          height: 118,
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          decoration: BoxDecoration(
            color: colors.surfaceContainerHighest,
            border: Border(top: BorderSide(color: colors.outlineVariant)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Fusions récentes',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return ActionChip(
                      avatar: Icon(Icons.picture_as_pdf, color: colors.primary),
                      label: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 190),
                        child: Text(
                          item.title,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PdfViewerScreen(initialPdfPath: item.path),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _preview(ColorScheme colors) {
    if (_pages.isEmpty) {
      return Center(child: Text('Aucun aperçu disponible', style: TextStyle(color: colors.onSurfaceVariant)));
    }
    final pageIndex = _selectedPageIndex.clamp(0, _pages.length - 1);
    final page = _pages[pageIndex];
    return Card(
      margin: const EdgeInsets.all(12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            dense: true,
            title: const Text('Aperçu'),
            subtitle: Text('Page ${page.pageNumber} · Rotation ${page.rotation}°'),
          ),
          Expanded(
            child: FutureBuilder<Uint8List>(
              future: _previewFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError || snapshot.data == null) {
                  return Center(
                    child: Text(
                      'Aperçu indisponible',
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  );
                }
                return SfPdfViewer.memory(
                  snapshot.data!,
                  key: ValueKey(
                    '${page.path}:${page.pageNumber}:${page.rotation}',
                  ),
                  controller: _previewController,
                  initialPageNumber: 1,
                  canShowScrollHead: false,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _previewController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Fusionner PDF')),
      body: DropTarget(
        onDragEntered: (_) => setState(() => _isDragging = true),
        onDragExited: (_) => setState(() => _isDragging = false),
        onDragDone: (details) async {
          if (!mounted) return;
          setState(() => _isDragging = false);
          final pdfs = <PlatformFile>[];
          var invalid = false;
          for (final item in details.files) {
            if (item.path.toLowerCase().endsWith('.pdf')) {
              pdfs.add(_platformFileFromPath(item.path));
            } else {
              invalid = true;
            }
          }
          if (pdfs.isNotEmpty) await _addFiles(pdfs);
          if (invalid && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Seuls les fichiers PDF sont acceptés.')),
            );
          }
        },
        child: _pages.isEmpty && !_isLoadingPages
            ? _emptyImportView(colors)
            : Column(
          children: [
            _addCard(colors),
            if (_isLoadingPages) const LinearProgressIndicator(),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _pages.isEmpty
                        ? const Center(child: Text('Aucune page sélectionnée'))
                        : ReorderableListView.builder(
                            padding: const EdgeInsets.only(bottom: 16),
                            itemCount: _pages.length,
                            onReorder: _reorderPages,
                            itemBuilder: _pageTile,
                          ),
                  ),
                  Expanded(flex: 2, child: _preview(colors)),
                ],
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: _isProcessing || _isLoadingPages ? null : _mergeFiles,
                    icon: _isProcessing
                        ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: colors.onPrimary, strokeWidth: 2))
                        : const Icon(Icons.merge_type),
                    label: Text(_isProcessing ? 'Fusion en cours...' : 'Fusionner les pages'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

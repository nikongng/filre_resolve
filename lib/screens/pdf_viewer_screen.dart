import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:pdfx/pdfx.dart' as px;
import 'package:desktop_drop/desktop_drop.dart'; // Importation du plugin de drag and drop natif
import 'package:path/path.dart' as p;

// Vos imports locaux existants
import '../screens/print_preview_screen.dart';
import '../screens/home_screen.dart';
import '../ai/ai_assistant_console.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';

class PdfViewerScreen extends StatefulWidget {
  final String? initialPdfPath;
  final String? pdfPath;

  const PdfViewerScreen({
    super.key,
    this.initialPdfPath,
    this.pdfPath,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  String? _pdfPath;
  final PdfViewerController _pdfViewerController = PdfViewerController();
  final TextEditingController _searchController = TextEditingController();

  final Map<int, Future<Uint8List?>> _thumbnailFutures = {};
  static const int _thumbnailCacheLimit = 5;
  px.PdfDocument? _thumbnailDocument;
  
  int? _pdfPageCount;
  int _currentPage = 1;
  int _thumbnailSessionId = 0;
  
  PdfTextSearchResult _searchResult = PdfTextSearchResult();
  
  bool _isSearching = false;
  bool _isDocumentLoaded = false;
  bool _showPdfViewer = true;
  bool _pageNavigationLocked = false;
  bool _isHovering = false;     // Pour l'effet de survol souris (Hover)
  bool _isDragging = false;     // Pour l'effet de survol de fichier à glisser (Drag)
  late Future<List<HistoryItem>> _recentPdfsFuture;
  
  late FocusNode _focusNode;
  int _viewerSwitchToken = 0;

  @override
  void initState() {
    super.initState();
    _recentPdfsFuture = _loadRecentPdfs();
    _focusNode = FocusNode();

    if (widget.pdfPath != null) {
      _pdfPath = widget.pdfPath;
    } else if (widget.initialPdfPath != null) {
      _pdfPath = widget.initialPdfPath;
    }

    if (_pdfPath != null) {
      _initThumbnailDocument(_pdfPath!);
      _recentPdfsFuture = _rememberPdf(_pdfPath!);
    }
  }

  Future<List<HistoryItem>> _loadRecentPdfs() async {
    final history = await DatabaseHelper.instance.getAllHistory();
    final recent = <HistoryItem>[];
    final seenPaths = <String>{};

    for (final item in history) {
      final path = item.path;
      if (!path.toLowerCase().endsWith('.pdf') || seenPaths.contains(path)) continue;
      if (await File(path).exists()) {
        recent.add(item);
        seenPaths.add(path);
      }
      if (recent.length == 5) break;
    }
    return recent;
  }

  Future<List<HistoryItem>> _rememberPdf(String path) async {
    await DatabaseHelper.instance.insertHistory(
      HistoryItem(
        title: p.basename(path),
        path: path,
        operation: 'Ouverture',
        date: DateTime.now(),
      ),
    );
    return _loadRecentPdfs();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchResult.clear();
    _pdfViewerController.dispose();
    _focusNode.dispose();
    _thumbnailDocument?.close();
    super.dispose();
  }

  Future<void> _initThumbnailDocument(String path) async {
    try {
      await _thumbnailDocument?.close();
      final document = await px.PdfDocument.openFile(path);
      if (!mounted || path != _pdfPath) {
        await document.close();
        return;
      }
      _thumbnailDocument = document;
    } catch (e) {
      debugPrint("Erreur ouverture miniature : $e");
    }
  }

  Future<Uint8List?> _loadThumbnail(int pageIndex) async {
    if (_pdfPath == null) return null;

    int retry = 0;
    while (_thumbnailDocument == null && retry < 10) {
      await Future.delayed(const Duration(milliseconds: 200));
      retry++;
    }

    if (_thumbnailDocument == null) return null;

    final session = _thumbnailSessionId;

    try {
      final page = await _thumbnailDocument!.getPage(pageIndex);
      final image = await page.render(
        width: page.width * 0.25,
        height: page.height * 0.25,
        format: px.PdfPageImageFormat.png,
      );

      await page.close();

      if (session != _thumbnailSessionId) {
        return null;
      }

      return image?.bytes;
    } catch (e) {
      debugPrint("Erreur miniature page $pageIndex : $e");
      return null;
    }
  }

  void _clearThumbnails() {
    _thumbnailSessionId++;
    _thumbnailFutures.clear();
    _pdfPageCount = null;
  }

  Future<Uint8List?> _thumbnailForPage(int pageNumber) {
    if (!_thumbnailFutures.containsKey(pageNumber)) {
      while (_thumbnailFutures.length >= _thumbnailCacheLimit) {
        _thumbnailFutures.remove(_thumbnailFutures.keys.first);
      }
    }
    return _thumbnailFutures.putIfAbsent(
      pageNumber,
      () => _loadThumbnail(pageNumber),
    );
  }

  void _jumpToPdfPage(int pageNumber) {
    if (!_isDocumentLoaded || _pdfPageCount == null) return;
    if (pageNumber < 1 || pageNumber > _pdfPageCount!) return;

    try {
      _pdfViewerController.jumpToPage(pageNumber);
    } catch (e) {
      debugPrint("Erreur navigation : $e");
    }
  }

  void _navigatePage({required bool forward}) {
    if (!_isDocumentLoaded || _pageNavigationLocked) return;

    _pageNavigationLocked = true;
    try {
      if (forward) {
        _pdfViewerController.nextPage();
      } else {
        _pdfViewerController.previousPage();
      }
    } catch (e) {
      debugPrint('Erreur navigation clavier : $e');
    }

    Future<void>.delayed(const Duration(milliseconds: 250), () {
      _pageNavigationLocked = false;
    });
  }

  void _changeZoom(double delta) {
    if (!_isDocumentLoaded) return;

    try {
      final currentZoom = _pdfViewerController.zoomLevel.toDouble();
      final nextZoom = (currentZoom + delta).clamp(0.5, 5.0).toDouble();
      _pdfViewerController.zoomLevel = nextZoom;
    } catch (e) {
      debugPrint('Erreur zoom : $e');
    }
  }

  void _scrollViewer({required bool down}) {
    if (!_isDocumentLoaded || _pageNavigationLocked) return;

    _pageNavigationLocked = true;
    try {
      final offset = _pdfViewerController.scrollOffset;
      final nextOffset = offset.dy + (down ? 300 : -300);
      _pdfViewerController.jumpTo(
        xOffset: offset.dx,
        yOffset: nextOffset < 0 ? 0 : nextOffset,
      );
    } catch (e) {
      debugPrint('Erreur défilement clavier : $e');
    }

    Future<void>.delayed(const Duration(milliseconds: 120), () {
      _pageNavigationLocked = false;
    });
  }

  Future<void> _pickPdf() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null && result.files.single.path != null) {
      if (!mounted) return;
      _loadNewPdf(result.files.single.path!);
    }
  }

  // Fonction centralisée de chargement d'un nouveau PDF (appelée par bouton et par drag-drop)
  void _loadNewPdf(String path) {
    final file = File(path);
    if (!path.toLowerCase().endsWith('.pdf') || !file.existsSync()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Fichier PDF introuvable.')),
        );
      }
      return;
    }
    if (path == _pdfPath && _showPdfViewer) return;

    final switchToken = ++_viewerSwitchToken;
    _recentPdfsFuture = _rememberPdf(path);
    setState(() {
      _showPdfViewer = false;
      _pdfPath = path;
      _currentPage = 1;
      _pageNavigationLocked = false;
      _searchController.clear();
      _searchResult.clear();
      _isSearching = false;
      _isDocumentLoaded = false;
      _clearThumbnails();
    });

    _initThumbnailDocument(path);
    _focusNode.requestFocus();

    // Syncfusion Windows doit terminer la fermeture native de l'ancien
    // document avant qu'une nouvelle instance ne soit créée.
    Future<void>.delayed(const Duration(milliseconds: 120), () {
      if (!mounted || switchToken != _viewerSwitchToken) return;
      setState(() {
        _showPdfViewer = true;
      });
    });
  }

  void _search(String value) {
    if (value.trim().isEmpty) {
      setState(() {
        _searchResult.clear();
      });
      return;
    }

    _searchResult.clear();
    _searchResult = _pdfViewerController.searchText(value);

    _searchResult.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });
  }

  void _closeSearch() {
    setState(() {
      _isSearching = false;
      _searchController.clear();
      _searchResult.clear();
    });
  }

  void _showPdfInfo() {
    if (_pdfPath == null) return;
    final file = File(_pdfPath!);

    if (!file.existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Le fichier PDF n’existe plus.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text("Informations du document"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Nom : ${file.path.split(Platform.pathSeparator).last}"),
              const SizedBox(height: 10),
              Text("Taille : ${(file.lengthSync() / 1024 / 1024).toStringAsFixed(2)} MB")
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Fermer"),
            )
          ],
        );
      },
    );
  }

  void _goHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  int _safePageNumber() {
    try {
      final page = _pdfViewerController.pageNumber;
      return page > 0 ? page : 1;
    } catch (_) {
      return 1;
    }
  }

  void _printPdfPreview() {
    if (_pdfPath == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PrintPreviewScreen(
          pdfPath: _pdfPath!,
        ),
      ),
    );
  }

  void _showAIAssistant() {
    if (_pdfPath == null || !_isDocumentLoaded) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, controller) {
            return Container(
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
              ),
              child: AIAssistantConsole(
                pdfPath: _pdfPath!,
                currentPage: _safePageNumber(),
                viewerController: _pdfViewerController,
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.keyP &&
            HardwareKeyboard.instance.isControlPressed) {
          _printPdfPreview();
          return KeyEventResult.handled;
        }

        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.pageDown) {
          _navigatePage(forward: true);
          return KeyEventResult.handled;
        }

        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.pageUp) {
          _navigatePage(forward: false);
          return KeyEventResult.handled;
        }

        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowDown) {
          _scrollViewer(down: true);
          return KeyEventResult.handled;
        }

        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.arrowUp) {
          _scrollViewer(down: false);
          return KeyEventResult.handled;
        }

        return KeyEventResult.ignored;
      },
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          title: _isSearching
              ? TextField(
                  controller: _searchController,
                  autofocus: true,
                  onSubmitted: _search,
                  decoration: const InputDecoration(
                    hintText: "Rechercher dans le PDF",
                    border: InputBorder.none,
                  ),
                )
              : Row(
                  children: [
                    const Icon(Icons.picture_as_pdf),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _pdfPath == null
                                ? "Lecteur PDF"
                                : _pdfPath!.split(Platform.pathSeparator).last,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (_pdfPageCount != null)
                            Text(
                              'Page $_currentPage / ${_pdfPageCount!}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                            ),
                        ],
                      ),
                    )
                  ],
                ),
          actions: [
            IconButton(
              icon: const Icon(Icons.home_outlined),
              tooltip: 'Accueil',
              onPressed: _goHome,
            ),
            if (_isSearching && _searchResult.hasResult)
              Center(
                child: Text(
                  "${_searchResult.currentInstanceIndex}/${_searchResult.totalInstanceCount}",
                ),
              ),
            if (_isSearching && _searchResult.hasResult)
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_up),
                onPressed: () => _searchResult.previousInstance(),
              ),
            if (_isSearching && _searchResult.hasResult)
              IconButton(
                icon: const Icon(Icons.keyboard_arrow_down),
                onPressed: () => _searchResult.nextInstance(),
              ),
            if (!_isSearching && _pdfPath != null)
              IconButton(
                icon: const Icon(Icons.zoom_out),
                tooltip: "Dézoomer",
                onPressed: _isDocumentLoaded ? () => _changeZoom(-0.25) : null,
              ),
            if (!_isSearching && _pdfPath != null)
              IconButton(
                icon: const Icon(Icons.zoom_in),
                tooltip: "Zoomer",
                onPressed: _isDocumentLoaded ? () => _changeZoom(0.25) : null,
              ),
            IconButton(
              icon: Icon(_isSearching ? Icons.close : Icons.search),
              tooltip: "Rechercher",
              onPressed: () {
                if (_isSearching) {
                  _closeSearch();
                } else {
                  setState(() {
                    _isSearching = true;
                  });
                }
              },
            ),
            if (_pdfPath != null && !_isSearching)
              IconButton(
                icon: const Icon(Icons.info_outline),
                tooltip: "Informations",
                onPressed: _showPdfInfo,
              ),
            if (_pdfPath != null && !_isSearching)
              IconButton(
                icon: const Icon(Icons.print),
                tooltip: "Imprimer (Ctrl+P)",
                onPressed: _printPdfPreview,
              ),
            IconButton(
              icon: const Icon(Icons.folder_open),
              tooltip: "Ouvrir PDF",
              onPressed: _pickPdf,
            )
          ],
        ),

        drawer: _pdfPath != null
            ? Drawer(
                child: Column(
                  children: [
                    const DrawerHeader(
                      decoration: BoxDecoration(color: Colors.blue),
                      child: Center(
                        child: Text(
                          "Miniatures des pages",
                          style: TextStyle(color: Colors.white, fontSize: 20),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _pdfPageCount != null
                          ? GridView.builder(
                              padding: const EdgeInsets.all(8),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 0.7,
                              ),
                              itemCount: _pdfPageCount!,
                              itemBuilder: (ctx, index) {
                                final pageNumber = index + 1;
                                final future = _thumbnailForPage(pageNumber);
                                return GestureDetector(
                                  onTap: () async {
                                    Navigator.pop(ctx);
                                    await Future.delayed(
                                      const Duration(milliseconds: 150),
                                    );
                                    _jumpToPdfPage(pageNumber);
                                  },
                                  child: FutureBuilder<Uint8List?>(
                                    future: future,
                                    builder: (context, snapshot) {
                                      if (snapshot.hasData) {
                                        return Image.memory(
                                          snapshot.data!,
                                          fit: BoxFit.cover,
                                        );
                                      }
                                      return const Center(
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      );
                                    },
                                  ),
                                );
                              },
                            )
                          : const Center(
                              child: Text("Chargement..."),
                            ),
                    )
                  ],
                ),
              )
            : null,

        // Nous enveloppons l'ensemble du contenu principal avec DropTarget pour intercepter les fichiers n'importe où
        body: DropTarget(
          onDragDone: (details) {
            if (details.files.isNotEmpty) {
              final droppedFile = details.files.first;
              if (droppedFile.path.toLowerCase().endsWith('.pdf')) {
                _loadNewPdf(droppedFile.path);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text(
                      "Format invalide. Veuillez déposer uniquement des fichiers PDF.",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    backgroundColor: theme.colorScheme.error,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
          },
          onDragEntered: (details) {
            setState(() {
              _isDragging = true;
            });
          },
          onDragExited: (details) {
            setState(() {
              _isDragging = false;
            });
          },
          child: Stack(
            children: [
              _pdfPath == null || !_showPdfViewer
                  ? _emptyState()
                  : SfPdfViewer.file(
                      File(_pdfPath!),
                      key: ValueKey('pdf-viewer-$_viewerSwitchToken'),
                      controller: _pdfViewerController,
                      onDocumentLoaded: (PdfDocumentLoadedDetails details) {
                        if (mounted) {
                          setState(() {
                            _isDocumentLoaded = true;
                            _pdfPageCount = details.document.pages.count;
                            _currentPage = _pdfViewerController.pageNumber > 0
                                ? _pdfViewerController.pageNumber
                                : 1;
                          });
                        }
                      },
                      onPageChanged: (PdfPageChangedDetails details) {
                        if (!mounted) return;
                        setState(() => _currentPage = details.newPageNumber);
                      },
                      onDocumentLoadFailed: (PdfDocumentLoadFailedDetails details) {
                        debugPrint("Erreur chargement PDF : ${details.error}");
                      },
                    ),
              
              // Un magnifique overlay d'importation globale qui apparaît quand l'utilisateur survole l'application avec son fichier PDF
              if (_isDragging && _pdfPath != null)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  color: theme.colorScheme.primary.withValues(alpha: 0.25),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: theme.colorScheme.primary,
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 30,
                            spreadRadius: 4,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.download_rounded,
                            size: 64,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            "Déposez pour changer de PDF !",
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),

        floatingActionButton: _pdfPath != null
            ? FloatingActionButton.extended(
                onPressed: _isDocumentLoaded ? _showAIAssistant : null,
                icon: _isDocumentLoaded
                    ? const Icon(Icons.auto_awesome)
                    : const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      ),
                label: Text(_isDocumentLoaded ? "Assistant IA" : "Chargement..."),
                backgroundColor: _isDocumentLoaded ? Colors.blueAccent : Colors.grey,
                foregroundColor: Colors.white,
              )
            : null,
      ),
    );
  }

  Widget _emptyState() {
    final theme = Theme.of(context);
    
    // Détermination dynamique des couleurs selon les états de survol (Hover / Drag)
    return SingleChildScrollView(
      child: Center(
        child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MouseRegion(
                  onEnter: (_) => setState(() => _isHovering = true),
                  onExit: (_) => setState(() => _isHovering = false),
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: _pickPdf,
                    child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 520),
                padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 32),
                decoration: BoxDecoration(
                  color: (_isHovering || _isDragging)
                      ? theme.colorScheme.primaryContainer
                      : theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: (_isHovering || _isDragging)
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                    width: (_isHovering || _isDragging) ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Icône de grande taille animée par survol / drag
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                      ),
                      child: AnimatedScale(
                        duration: const Duration(milliseconds: 200),
                        scale: _isDragging ? 1.25 : (_isHovering ? 1.1 : 1.0),
                        child: Icon(
                          _isDragging
                              ? Icons.file_download_outlined
                              : Icons.picture_as_pdf_outlined,
                          size: 64,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    
                    // Titre dynamique
                    Text(
                      _isDragging ? 'Déposez le fichier ici !' : 'Ouvrir un PDF',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    
                    // Sous-titre dynamique
                    Text(
                      _isDragging 
                          ? 'Relâchez le bouton pour ouvrir instantanément le document.'
                          : 'Glissez-déposez votre fichier ici ou cliquez pour parcourir vos fichiers',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 38,
                      child: FilledButton(
                        onPressed: _pickPdf,
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(22),
                          ),
                        ),
                        child: const Text(
                          'Sélectionner un fichier',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Ou glissez-déposez un PDF depuis votre ordinateur',
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                  ],
                  ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _recentPdfsSection(theme),
              ],
            ),
        ),
        ),
      ),
    );
  }

  Widget _recentPdfsSection(ThemeData theme) {
    return FutureBuilder<List<HistoryItem>>(
      future: _recentPdfsFuture,
      builder: (context, snapshot) {
        final recent = snapshot.data ?? const <HistoryItem>[];
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          );
        }
        if (recent.isEmpty) return const SizedBox.shrink();

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PDF récemment utilisés',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              ...recent.map(
                (item) => Material(
                  color: Colors.transparent,
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.picture_as_pdf, color: theme.colorScheme.primary),
                    title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(item.operation, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => _loadNewPdf(item.path),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

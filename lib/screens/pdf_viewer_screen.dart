import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sync_pdf;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:pdfx/pdfx.dart' as px;
import '../ai/ai_assistant_console.dart';

class PdfViewerScreen extends StatefulWidget {
  final String? initialPdfPath;

  const PdfViewerScreen({
    super.key,
    this.initialPdfPath,
  });

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  String? _pdfPath;
  final PdfViewerController _pdfViewerController = PdfViewerController();
  final TextEditingController _searchController = TextEditingController();
  
  PdfTextSearchResult _searchResult = PdfTextSearchResult();
  bool _isSearching = false;
  int _currentPage = 1;
  int _pageCount = 0;
  px.PdfDocument? _drawerDocument;
  int _drawerPageCount = 0;
  final List<Uint8List?> _pageThumbnails = [];
  
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    
    _pdfViewerController.addListener(() {
      if (!mounted) return;
      setState(() {
        _currentPage = _pdfViewerController.pageNumber > 0 ? _pdfViewerController.pageNumber : 1;
        _pageCount = _pdfViewerController.pageCount > 0 ? _pdfViewerController.pageCount : _pageCount;
      });
    });

    if (widget.initialPdfPath != null) {
      _pdfPath = widget.initialPdfPath;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchResult.clear();
    _pdfViewerController.dispose();
    _drawerDocument?.close();
    _focusNode.dispose();
    super.dispose();
  }

  // ==========================
  // OUVERTURE PDF
  // ==========================
  Future<void> _pickPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );

    if (result != null && result.files.single.path != null) {
      _drawerDocument?.close();
      setState(() {
        _pdfPath = result.files.single.path;
        _searchController.clear();
        _searchResult.clear();
        _isSearching = false;
        _drawerPageCount = 0;
        _pageThumbnails.clear();
      });
      _focusNode.requestFocus();
    }
  }

  // ==========================
  // RECHERCHE PDF
  // ==========================
  void _search(String value) {
    if (value.trim().isEmpty) {
      setState(() => _searchResult.clear());
      return;
    }

    _searchResult.clear();
    _searchResult = _pdfViewerController.searchText(value);
    _searchResult.addListener(() {
      if (mounted) setState(() {});
    });
  }

  void _closeSearch() {
    setState(() {
      _isSearching = false;
      _searchController.clear();
      _searchResult.clear();
    });
  }

  // ==========================
  // INFORMATIONS PDF
  // ==========================
  void _showPdfInfo() {
    if (_pdfPath == null) return;
    showDialog(
      context: context,
      builder: (context) {
        final file = File(_pdfPath!);
        final fileName = file.path.contains('/') ? file.path.split('/').last : file.path.split('\\').last;

        return AlertDialog(
          title: const Text("Informations du document"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Nom : $fileName"),
              const SizedBox(height: 10),
              Text("Taille : ${(file.lengthSync() / 1024 / 1024).toStringAsFixed(2)} MB"),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Fermer"),
            )
          ],
        );
      }
    );
  }

  // ==========================
  // IMPRESSION & IA
  // ==========================
  void _showAdvancedPrintMenu() {
    if (_pdfPath == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.9,
        minChildSize: 0.6,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => AdvancedPrintConsole(
          pdfPath: _pdfPath!,
          currentPage: _pdfViewerController.pageNumber,
        ),
      ),
    );
  }

  void _showAIAssistant() {
    if (_pdfPath == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, controller) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: AIAssistantConsole(
            pdfPath: _pdfPath!,
            currentPage: _pdfViewerController.pageNumber,
            viewerController: _pdfViewerController,
          ),
        ),
      ),
    );
  }

  Future<void> _preparePageThumbnails() async {
    if (_pdfPath == null) return;

    try {
      _drawerDocument?.close();
      _drawerDocument = await px.PdfDocument.openFile(_pdfPath!);
      final pageCount = _drawerDocument!.pagesCount;
      _pageThumbnails.clear();
      _pageThumbnails.addAll(List<Uint8List?>.filled(pageCount, null));

      if (!mounted) return;
      setState(() {
        _drawerPageCount = pageCount;
      });

      for (int pageIndex = 1; pageIndex <= pageCount; pageIndex++) {
        final page = await _drawerDocument!.getPage(pageIndex);
        final image = await page.render(
          width: (page.width * 0.25).clamp(100.0, 300.0),
          height: (page.height * 0.25).clamp(140.0, 420.0),
          format: px.PdfPageImageFormat.png,
        );
        await page.close();

        if (!mounted) return;
        setState(() {
          _pageThumbnails[pageIndex - 1] = image?.bytes;
        });
      }
    } catch (e) {
      debugPrint('Thumbnail generation failed: $e');
    }
  }

  // ==========================
  // BUILD
  // ==========================
  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.keyP &&
              (HardwareKeyboard.instance.isControlPressed || HardwareKeyboard.instance.isMetaPressed)) {
            _showAdvancedPrintMenu();
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.pageDown) {
            _pdfViewerController.nextPage();
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.pageUp) {
            _pdfViewerController.previousPage();
            return KeyEventResult.handled;
          }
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
                      child: Text(
                        _pdfPath == null
                            ? "Lecteur PDF"
                            : (_pdfPath!.contains('/') ? _pdfPath!.split('/').last : _pdfPath!.split('\\').last),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (_pdfPath != null && _pageCount > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        "$_currentPage / $_pageCount",
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ],
                  ],
                ),
          actions: [
            if (_isSearching && _searchResult.hasResult)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  child: Text(
                    "${_searchResult.currentInstanceIndex}/${_searchResult.totalInstanceCount}",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            if (_isSearching && _searchResult.hasResult)
              IconButton(icon: const Icon(Icons.keyboard_arrow_up), onPressed: () => _searchResult.previousInstance()),
            if (_isSearching && _searchResult.hasResult)
              IconButton(icon: const Icon(Icons.keyboard_arrow_down), onPressed: () => _searchResult.nextInstance()),
            if (!_isSearching && _pdfPath != null) ...[
              IconButton(
                icon: const Icon(Icons.zoom_out),
                tooltip: "Dézoomer",
                onPressed: () {
                  final newZoom = _pdfViewerController.zoomLevel - 0.25;
                  _pdfViewerController.zoomLevel = newZoom < 0.20 ? 0.20 : newZoom;
                }
              ),
              IconButton(icon: const Icon(Icons.zoom_in), tooltip: "Zoomer", onPressed: () => _pdfViewerController.zoomLevel += 0.25),
            ],
            IconButton(
              icon: Icon(_isSearching ? Icons.close : Icons.search),
              tooltip: "Rechercher",
              onPressed: () {
                if (_isSearching) {
                  _closeSearch();
                } else {
                  setState(() => _isSearching = true);
                }
              },
            ),
            if (_pdfPath != null && !_isSearching)
              IconButton(icon: const Icon(Icons.info_outline), tooltip: "Informations", onPressed: _showPdfInfo),
            if (_pdfPath != null && !_isSearching)
              IconButton(icon: const Icon(Icons.print), tooltip: "Imprimer (Ctrl+P)", onPressed: _showAdvancedPrintMenu),
            IconButton(icon: const Icon(Icons.folder_open), tooltip: "Ouvrir PDF", onPressed: _pickPdf),
          ],
        ),
        drawer: _pdfPath != null ? Drawer(
          child: Column(
            children: [
              DrawerHeader(
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary),
                child: Center(child: Text("Miniatures des pages", style: TextStyle(color: Theme.of(context).colorScheme.onPrimary, fontSize: 20))),
              ),
              Expanded(
                child: _drawerPageCount == 0
                    ? const Center(child: CircularProgressIndicator())
                    : GridView.builder(
                        padding: const EdgeInsets.all(8),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 0.75,
                        ),
                        itemCount: _drawerPageCount,
                        itemBuilder: (ctx, i) {
                          return InkWell(
                            onTap: () {
                              _pdfViewerController.jumpToPage(i + 1);
                              Navigator.pop(context);
                            },
                            child: Card(
                              clipBehavior: Clip.hardEdge,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: _pageThumbnails.length > i && _pageThumbnails[i] != null
                                        ? Image.memory(
                                            _pageThumbnails[i]!,
                                            fit: BoxFit.cover,
                                          )
                                        : Container(
                                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                            child: const Center(child: CircularProgressIndicator()),
                                          ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: Text(
                                      'Page ${i + 1}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              )
            ],
          ),
        ) : null,
        body: _pdfPath == null
            ? _emptyState()
            : SfPdfViewer.file(
                File(_pdfPath!),
                controller: _pdfViewerController,
                onDocumentLoaded: (PdfDocumentLoadedDetails details) {
                  if (!mounted) return;
                  setState(() {
                    _pageCount = _pdfViewerController.pageCount > 0 ? _pdfViewerController.pageCount : details.document.pages.count;
                    _currentPage = _pdfViewerController.pageNumber > 0 ? _pdfViewerController.pageNumber : 1;
                  });
                  _preparePageThumbnails();
                },
              ),
        floatingActionButton: _pdfPath != null 
          ? FloatingActionButton.extended(
              onPressed: _showAIAssistant,
              icon: const Icon(Icons.auto_awesome),
              label: const Text("Assistant IA"),
              backgroundColor: Colors.blueAccent,
              foregroundColor: Colors.white,
            )
          : null,
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.picture_as_pdf, size: 90, color: Colors.grey),
          const SizedBox(height: 20),
          const Text("Aucun document PDF ouvert", style: TextStyle(fontSize: 18)),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _pickPdf,
            icon: const Icon(Icons.folder_open),
            label: const Text("Ouvrir un PDF"),
          )
        ],
      ),
    );
  }
}

// =======================================================
// CONSOLE D'IMPRESSION AVANCÉE 
// =======================================================
class AdvancedPrintConsole extends StatefulWidget {
  final String pdfPath;
  final int currentPage;

  const AdvancedPrintConsole({
    super.key,
    required this.pdfPath,
    required this.currentPage,
  });

  @override
  State<AdvancedPrintConsole> createState() => _AdvancedPrintConsoleState();
}

class _AdvancedPrintConsoleState extends State<AdvancedPrintConsole> {
  px.PdfDocument? _document;
  int _pageCount = 0;
  bool _loading = true;
  bool _printing = false;

  bool _color = true;
  String _quality = "standard";
  String _range = "all";
  String _size = "A4";
  String _orientation = "portrait";

  final TextEditingController _pages = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _document = await px.PdfDocument.openFile(widget.pdfPath);
      _pageCount = _document!.pagesCount;
    } catch (e) {
      debugPrint(e.toString());
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _document?.close();
    super.dispose();
  }

  Future<px.PdfPageImage?> _preview() async {
    if (_document == null) return null;
    final page = await _document!.getPage(widget.currentPage);
    double scale = _quality == "draft" ? 0.5 : (_quality == "high" ? 2.0 : 1.0);
    final image = await page.render(
      width: page.width * scale,
      height: page.height * scale,
      format: px.PdfPageImageFormat.png,
    );
    await page.close();
    return image;
  }

  Set<int> _selectedPages() {
    if (_range == "all") return { for (int i = 1; i <= _pageCount; i++) i };
    if (_range == "current") return { widget.currentPage };

    final result = <int>{};
    for (final part in _pages.text.split(",")) {
      if (part.contains("-")) {
        final p = part.split("-");
        final start = int.tryParse(p[0].trim()) ?? 1;
        final end = int.tryParse(p[1].trim()) ?? _pageCount;
        for (int i = start; i <= end; i++) {
          if (i >= 1 && i <= _pageCount) result.add(i);
        }
      } else {
        final page = int.tryParse(part.trim());
        if (page != null && page >= 1 && page <= _pageCount) result.add(page);
      }
    }
    return result;
  }

  Future<void> _print() async {
    setState(() => _printing = true);

    try {
      File source = File(widget.pdfPath);
      Uint8List bytes = await source.readAsBytes();

      if (_range != "all") {
        final document = sync_pdf.PdfDocument(inputBytes: bytes);
        final pages = _selectedPages();
        for (int i = document.pages.count - 1; i >= 0; i--) {
          if (!pages.contains(i + 1)) document.pages.removeAt(i);
        }
        bytes = Uint8List.fromList(await document.save());
        document.dispose();
      }

      PdfPageFormat format = PdfPageFormat.a4;
      if (_size == "Letter") format = PdfPageFormat.letter;
      if (_size == "Legal") format = PdfPageFormat.legal;
      if (_orientation == "landscape") format = format.landscape;

      final safeFileName = source.path.contains('/') ? source.path.split('/').last : source.path.split('\\').last;

      if (mounted) Navigator.pop(context);

      await Printing.layoutPdf(
        name: safeFileName,
        format: format,
        onLayout: (PdfPageFormat f) async => bytes,
      );

    } catch (e) {
      debugPrint("Erreur impression : $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Impression PDF")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            _previewBox(),
            const SizedBox(height: 25),
            _section("Pages", Column(
              children: [
                RadioListTile(title: const Text("Toutes les pages"), value: "all", groupValue: _range, onChanged: (v) => setState(() => _range = v!)),
                RadioListTile(title: Text("Page actuelle (${widget.currentPage})"), value: "current", groupValue: _range, onChanged: (v) => setState(() => _range = v!)),
                RadioListTile(title: const Text("Pages personnalisées"), value: "custom", groupValue: _range, onChanged: (v) => setState(() => _range = v!)),
                if (_range == "custom")
                  TextField(controller: _pages, decoration: const InputDecoration(hintText: "Exemple : 1-3,5", border: OutlineInputBorder())),
              ],
            )),
            const SizedBox(height: 20),
            _section("Mise en page", Row(
              children: [
                Expanded(child: DropdownButtonFormField(
                  initialValue: _size,
                  items: ["A4", "Letter", "Legal"].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (v) => setState(() => _size = v!),
                )),
                const SizedBox(width: 10),
                Expanded(child: DropdownButtonFormField(
                  initialValue: _orientation,
                  items: const [
                    DropdownMenuItem(value: "portrait", child: Text("Portrait")),
                    DropdownMenuItem(value: "landscape", child: Text("Paysage")),
                  ],
                  onChanged: (v) => setState(() => _orientation = v!),
                ))
              ],
            )),
            const SizedBox(height: 20),
            _section("Qualité", Column(
              children: [
                SwitchListTile(title: const Text("Aperçu en couleur"), value: _color, onChanged: (v) => setState(() => _color = v)),
                DropdownButtonFormField(
                  initialValue: _quality,
                  items: const [
                    DropdownMenuItem(value: "draft", child: Text("Brouillon")),
                    DropdownMenuItem(value: "standard", child: Text("Standard")),
                    DropdownMenuItem(value: "high", child: Text("Haute qualité")),
                  ],
                  onChanged: (v) => setState(() => _quality = v!),
                )
              ],
            )),
            const SizedBox(height: 30),
            FilledButton.icon(
              icon: _printing 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                  : const Icon(Icons.print),
              label: Text(_printing ? "Préparation..." : "Imprimer"),
              onPressed: _printing ? null : _print,
            )
          ],
        ),
      ),
    );
  }

  Widget _section(String title, Widget child) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            child,
          ],
        ),
      ),
    );
  }

  Widget _previewBox() {
    Widget previewImage = FutureBuilder<px.PdfPageImage?>(
      future: _preview(),
      builder: (c, s) {
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        return Image.memory(s.data!.bytes, fit: BoxFit.contain);
      },
    );

    if (!_color) {
      previewImage = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0,      0,      0,      1, 0,
        ]),
        child: previewImage,
      );
    }

    return Center(
      child: Container(
        height: _orientation == 'portrait' ? 250 : 180,
        width: _orientation == 'portrait' ? 180 : 250,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [BoxShadow(blurRadius: 10, color: Colors.black26)]
        ),
        child: _loading ? const Center(child: CircularProgressIndicator()) : previewImage,
      ),
    );
  }
}
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:printing/printing.dart';
import 'package:pdfx/pdfx.dart' as px;

class PdfViewerScreen extends StatefulWidget {
  final String? initialPdfPath;
  
  const PdfViewerScreen({super.key, this.initialPdfPath});

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  String? _pdfPath;
  final PdfViewerController _pdfViewerController = PdfViewerController();
  final TextEditingController _searchController = TextEditingController();
  
  PdfTextSearchResult _searchResult = PdfTextSearchResult();
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialPdfPath != null) {
      _pdfPath = widget.initialPdfPath;
    }
  }

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom, 
      allowedExtensions: ['pdf']
    );
    if (result != null && result.files.single.path != null) {
      setState(() {
        _pdfPath = result.files.single.path;
        _isSearching = false;
        _searchController.clear();
      });
    }
  }

  void _showAdvancedPrintMenu() {
    if (_pdfPath == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.9,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return AdvancedPrintConsole(
              pdfPath: _pdfPath!,
              currentPage: _pdfViewerController.pageNumber,
              scrollController: scrollController,
            );
          },
        );
      },
    );
  }

  void _performSearch(String query) {
    if (query.isEmpty) return;
    _searchResult = _pdfViewerController.searchText(query);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _isSearching 
            ? TextField(
                controller: _searchController,
                decoration: const InputDecoration(hintText: 'Rechercher...', border: InputBorder.none),
                textInputAction: TextInputAction.search,
                onSubmitted: _performSearch,
                autofocus: true,
              )
            : const Text('Lecteur PDF'),
        actions: [
          if (_pdfPath != null) ...[
            IconButton(icon: Icon(_isSearching ? Icons.close : Icons.search), onPressed: () {
              setState(() { _isSearching = !_isSearching; });
            }),
            IconButton(icon: const Icon(Icons.print_rounded), onPressed: _showAdvancedPrintMenu),
          ],
          IconButton(icon: const Icon(Icons.folder_open_rounded), onPressed: _pickFile),
        ],
      ),
      body: SfPdfViewer.file(
        File(_pdfPath!),
        controller: _pdfViewerController,
      ),
    );
  }
}

class AdvancedPrintConsole extends StatefulWidget {
  final String pdfPath;
  final int currentPage;
  final ScrollController scrollController;

  const AdvancedPrintConsole({super.key, required this.pdfPath, required this.currentPage, required this.scrollController});

  @override
  State<AdvancedPrintConsole> createState() => _AdvancedPrintConsoleState();
}

class _AdvancedPrintConsoleState extends State<AdvancedPrintConsole> {
  final bool _isColor = true;
  px.PdfDocument? _pdfxDoc;
  int _totalPagesCount = 0;
  Set<int> _selectedPages = {};
  bool _loadingDoc = true;

  @override
  void initState() {
    super.initState();
    _loadPdfForPreview();
  }

  Future<void> _loadPdfForPreview() async {
    _pdfxDoc = await px.PdfDocument.openFile(widget.pdfPath);
    _totalPagesCount = _pdfxDoc!.pagesCount;
    _selectedPages = List.generate(_totalPagesCount, (index) => index + 1).toSet();
    setState(() => _loadingDoc = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: widget.scrollController,
      children: [
        // Rendu de la vignette
        ColorFiltered(
          colorFilter: _isColor ? ColorFilter.mode(Colors.transparent, BlendMode.clear) : const ColorFilter.matrix(<double>[
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0,      0,      0,      1, 0,
          ]),
          child: FutureBuilder<px.PdfPageImage?>(
            future: _renderPageThumbnail(1),
            builder: (context, snapshot) {
              if (snapshot.hasData) {
                return Image.memory(snapshot.data!.bytes);
              }
              return const CircularProgressIndicator();
            },
          ),
        ),
      ],
    );
  }

  Future<px.PdfPageImage?> _renderPageThumbnail(int pageNum) async {
    final page = await _pdfxDoc!.getPage(pageNum);
    final image = await page.render(
      width: page.width / 3,
      height: page.height / 3,
      format: px.PdfPageImageFormat.png,
    );
    await page.close();
    return image;
  }
}
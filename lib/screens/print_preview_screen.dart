import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // Pour compute (Isolate)
import 'package:image/image.dart' as img;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sync_pdf; // Pour la manipulation des pages
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../services/printer_native_service.dart';
import '../services/pdf_file_guard.dart';

/// Fonction exécutée dans un Isolate séparé pour générer le PDF filtré
/// afin de ne pas bloquer l'interface utilisateur lors d'un calcul lourd
Map<String, dynamic> _filterPdfIsolate(Map<String, dynamic> params) {
  try {
    final Uint8List originalBytes = params['bytes'];
    final List<int> pagesToKeep = params['pagesToKeep'];

    final document = sync_pdf.PdfDocument(inputBytes: originalBytes);
    
    // Il faut supprimer de la fin vers le début pour ne pas décaler les index des pages restantes
    for (int i = document.pages.count - 1; i >= 0; i--) {
      if (!pagesToKeep.contains(i + 1)) {
        document.pages.removeAt(i);
      }
    }
    
    final newBytes = Uint8List.fromList(document.saveSync());
    document.dispose(); // Libération cruciale de la mémoire native
    return {'success': true, 'bytes': newBytes};
  } catch (e) {
    return {'success': false, 'error': e.toString()};
  }
}

class PrintPreviewScreen extends StatefulWidget {
  final String pdfPath;

  const PrintPreviewScreen({
    super.key,
    required this.pdfPath,
  });

  @override
  State<PrintPreviewScreen> createState() => _PrintPreviewScreenState();
}

class _PrintPreviewScreenState extends State<PrintPreviewScreen> {
  final PdfViewerController _pdfViewerController = PdfViewerController();

  bool _printing = false;
  bool _cancelPrint = false;
  double _printProgress = 0;
  String _printStatus = '';

  // Variables pour la gestion des pages
  int _currentPage = 1;
  int _currentSourcePage = 1;
  int _totalPages = 0;
  int _originalTotalPages = 0; // Sauvegarde du nombre total de pages réelles du document
  
  // Variables pour la prévisualisation filtrée en temps réel
  Uint8List? _filteredPdfBytes; // Stocke le PDF recadré temporairement en mémoire RAM
  bool _isUpdatingPreview = false;
  String? _pageRangeError;
  Timer? _debounceTimer;

  bool _showPrintSettings = true;

  // Liste des imprimantes et statut matériel
  List<Printer> _printers = [];
  Printer? _selectedPrinter;
  bool _isLoadingPrinters = true;
  
  final Map<String, String> _printerStatuses = {};
  final Map<String, bool> _isCheckingStatusMap = {};

  // Paramètres d'impression
  String _printColorMode = 'Couleur';
  String _printOrientation = 'Portrait';
  String _printQuality = 'Bonne qualité';
  String _paperFormat = 'A4';
  String _printPageRange = 'Toutes';
  final TextEditingController _customPageRangeController = TextEditingController();

  PdfPageFormat get _selectedPdfPageFormat {
    final baseFormat = switch (_paperFormat) {
      'A3' => PdfPageFormat.a3,
      'Letter' => PdfPageFormat.letter,
      'Legal' => PdfPageFormat.legal,
      _ => PdfPageFormat.a4,
    };

    final orientedFormat =
        _printOrientation == 'Paysage' ? baseFormat.landscape : baseFormat.portrait;

    return orientedFormat.copyWith(
      marginTop: 0,
      marginBottom: 0,
      marginLeft: 0,
      marginRight: 0,
    );
  }

  double get _selectedPrintDpi => switch (_printQuality) {
        'Brouillon' => 110,
        'Haute qualité' => 300,
        _ => 180,
      };

  int get _selectedJpegQuality => switch (_printQuality) {
        'Brouillon' => 65,
        'Haute qualité' => 95,
        _ => 82,
      };

  @override
  void initState() {
    super.initState();
    _fetchPrinters();
  }

  Future<void> _fetchPrinters() async {
    try {
      final printers = await Printing.listPrinters();
      
      if (mounted) {
        setState(() {
          _printers = printers;
          if (_printers.isNotEmpty) {
            _selectedPrinter = _printers.cast<Printer?>().firstWhere(
              (p) => p?.isDefault == true,
              orElse: () => _printers.first,
            );
          }
          _isLoadingPrinters = false;
        });
        
        // Lance le diagnostic en parallèle pour toutes les imprimantes
        for (var printer in _printers) {
          _checkStatusForPrinter(printer.name);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingPrinters = false;
        });
      }
    }
  }

  Future<void> _checkStatusForPrinter(String printerName) async {
    if (!mounted) return;
    setState(() {
      _isCheckingStatusMap[printerName] = true;
      _printerStatuses[printerName] = "Vérification matérielle...";
    });

    String rawStatus = "READY";
    if (Platform.isWindows) {
      rawStatus = await PrinterNativeService.getRealStatus(printerName);
    }

    if (mounted) {
      setState(() {
        _isCheckingStatusMap[printerName] = false;
        _printerStatuses[printerName] = PrinterNativeService.translateStatus(rawStatus);
      });
    }
  }

  String get _currentPhysicalStatus {
    if (_selectedPrinter == null) return "Aucune imprimante";
    return _printerStatuses[_selectedPrinter!.name] ?? "Vérification...";
  }

  bool get _currentIsChecking {
    if (_selectedPrinter == null) return false;
    return _isCheckingStatusMap[_selectedPrinter!.name] ?? false;
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _customPageRangeController.dispose();
    _pdfViewerController.dispose();
    super.dispose();
  }

  /// Analyse et valide la syntaxe de saisie de page (Ex: "1-5, 8, 12-15")
  List<int> _parsePageRange(String rangeText, int maxPages) {
    Set<int> pages = {};
    final sanitized = rangeText.replaceAll(' ', '');
    if (sanitized.isEmpty) return [];

    final parts = sanitized.split(',');
    for (var part in parts) {
      if (part.isEmpty) continue;
      if (part.contains('-')) {
        final range = part.split('-');
        if (range.length != 2) throw const FormatException("Format de plage invalide");
        
        int start = int.parse(range[0]);
        int end = int.parse(range[1]);
        
        if (start > end) {
          int temp = start;
          start = end;
          end = temp;
        }
        
        for (int i = start; i <= end; i++) {
          if (i < 1 || i > maxPages) throw const FormatException("Plage de pages dépassée");
          pages.add(i);
        }
      } else {
        int p = int.parse(part);
        if (p < 1 || p > maxPages) throw const FormatException("Page hors limites");
        pages.add(p);
      }
    }
    
    final result = pages.toList()..sort();
    if (result.isEmpty) throw const FormatException("Aucune page");
    return result;
  }

  /// Récupère le PDF d'origine et le filtre de manière asynchrone pour l'aperçu
  Future<void> _applyPageFilter() async {
    if (_originalTotalPages == 0) return; 

    if (_printPageRange == 'Toutes') {
      setState(() {
        _pageRangeError = null;
        _filteredPdfBytes = null; // Rétablit l'aperçu complet
        _isUpdatingPreview = false;
      });
      return;
    }

    String textToParse = "";
    if (_printPageRange == 'Page actuelle') {
      textToParse = _currentPage.toString();
    } else {
      textToParse = _customPageRangeController.text.trim();
    }

    if (textToParse.isEmpty) {
      setState(() {
        _pageRangeError = null;
        _filteredPdfBytes = null;
      });
      return;
    }

    List<int> pagesToKeep = [];
    try {
      pagesToKeep = _parsePageRange(textToParse, _originalTotalPages);
      setState(() {
        _pageRangeError = null;
      });
    } catch (e) {
      setState(() {
        _pageRangeError = "Plage dépassée ou invalide. (Max: $_originalTotalPages)";
      });
      return; 
    }

    setState(() {
      _isUpdatingPreview = true;
    });

    try {
      final originalBytes = await File(widget.pdfPath).readAsBytes();
      
      // Utilisation du Thread Isolate en tâche de fond
      final result = await compute(_filterPdfIsolate, {
        'bytes': originalBytes,
        'pagesToKeep': pagesToKeep,
      });

      if (mounted) {
        if (result['success']) {
          setState(() {
            _filteredPdfBytes = result['bytes'];
            _isUpdatingPreview = false;
          });
        } else {
          setState(() {
            _isUpdatingPreview = false;
            _pageRangeError = "Échec de la génération de l'aperçu.";
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUpdatingPreview = false;
          _pageRangeError = "Erreur de chargement du fichier.";
        });
      }
    }
  }

  void _onCustomRangeChanged(String value) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    // Évite l'overload de calcul en attendant que l'utilisateur finisse sa frappe (600ms)
    _debounceTimer = Timer(const Duration(milliseconds: 600), () {
      _applyPageFilter();
    });
  }

  Future<Uint8List> _sourcePdfBytesForPrint() async {
    await PdfFileGuard.ensureReadable(widget.pdfPath);
    return _filteredPdfBytes ?? await File(widget.pdfPath).readAsBytes();
  }

  Uint8List _encodeRasterForPrint(PdfRaster raster) {
    final image = img.Image.fromBytes(
      width: raster.width,
      height: raster.height,
      bytes: raster.pixels.buffer,
      bytesOffset: raster.pixels.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );

    final printImage =
        _printColorMode == 'Noir et blanc' ? img.grayscale(image) : image;

    return Uint8List.fromList(
      img.encodeJpg(printImage, quality: _selectedJpegQuality),
    );
  }

  String _buildPrintJobName() {
    final safeColor = _printColorMode.replaceAll(' ', '_');
    final safePaper = _paperFormat.replaceAll(' ', '_');
    final safeOrientation = _printOrientation.replaceAll(' ', '_');
    return 'Document_Impression_${safePaper}_${safeOrientation}_$safeColor';
  }

  Future<Uint8List> _buildPrintReadyPdf(
    Uint8List sourceBytes, {
    void Function(int page, int total)? onProgress,
  }) async {
    final pageFormat = _selectedPdfPageFormat;
    final dpi = _selectedPrintDpi;
    final document = pw.Document();
    var pageCount = 0;

    await for (final raster in Printing.raster(sourceBytes, dpi: dpi)) {
      if (_cancelPrint) {
        throw Exception('Impression annulée.');
      }
      pageCount++;
      onProgress?.call(pageCount, _originalTotalPages);
      final image = pw.MemoryImage(_encodeRasterForPrint(raster), dpi: dpi);

      document.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.FullPage(
            ignoreMargins: true,
            child: pw.SizedBox.expand(
              child: pw.Container(
                color: PdfColors.white,
                child: pw.Center(
                  child: pw.Image(image, fit: pw.BoxFit.contain),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (pageCount == 0) {
      throw Exception("Aucune page à imprimer.");
    }

    return document.save();
  }

  Future<void> _printPdf() async {
    if (_currentPhysicalStatus.contains('Déconnectée') || _currentPhysicalStatus.contains('Erreur') || _currentPhysicalStatus.contains('Bourrage')) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: const Text("L'imprimante n'est pas prête pour l'impression."),
        ),
      );
      return; 
    }

    if (_pageRangeError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          content: const Text("Veuillez corriger les erreurs de pages avant d'imprimer."),
        ),
      );
      return;
    }

    try {
      setState(() {
        _printing = true;
        _cancelPrint = false;
        _printProgress = 0;
        _printStatus = 'Préparation du document…';
      });

      String finalPageRange = 'Toutes';
      if (_printPageRange == 'Personnalisé') {
        finalPageRange = _customPageRangeController.text.trim();
        if (finalPageRange.isEmpty) {
          throw Exception("Veuillez spécifier la liste de pages à imprimer.");
        }
      } else if (_printPageRange == 'Page actuelle') {
        finalPageRange = _currentSourcePage.toString();
      }

      if (_selectedPrinter == null) {
        throw Exception("Sélectionnez une imprimante.");
      }

      final printer = _selectedPrinter!;
      final printerName = printer.name;
      final bytesToPrint = await _buildPrintReadyPdf(
        await _sourcePdfBytesForPrint(),
        onProgress: (page, total) {
          if (!mounted) return;
          setState(() {
            _printProgress = total > 0 ? page / total : 0;
            _printStatus = 'Préparation de la page $page${total > 0 ? ' / $total' : ''}…';
          });
        },
      );

      final success = await Printing.directPrintPdf(
        printer: printer,
        format: _selectedPdfPageFormat,
        dynamicLayout: false,
        usePrinterSettings: true,
        name: _buildPrintJobName(),
        onLayout: (_) async => bytesToPrint,
      );

      if (!success) {
        throw Exception("L'impression a été annulée ou rejetée par le système.");
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.primary,
            content: Text(
              "Impression envoyée : $printerName (Pages : $finalPageRange, Mode : $_printColorMode, Papier : $_paperFormat $_printOrientation, Qualité : $_printQuality)",
              style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
            ),
          ),
        );
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
            content: Text(e.toString().replaceAll('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _printing = false;
        });
      }
    }
  }

  void _previousPage() => _pdfViewerController.previousPage();
  void _nextPage() => _pdfViewerController.nextPage();

  Future<void> _printViaSystem() async {
    if (_pageRangeError != null) return;
    try {
      setState(() {
        _printing = true;
        _cancelPrint = false;
        _printProgress = 0;
        _printStatus = 'Ouverture de l’impression système…';
      });

      final bytes = await _sourcePdfBytesForPrint();
      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => bytes,
        name: _buildPrintJobName(),
        format: _selectedPdfPageFormat,
        dynamicLayout: false,
        usePrinterSettings: true,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.error,
            content: Text("Erreur d'impression système : $e"),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _printing = false;
        });
      }
    }
  }

  void _cancelPrinting() {
    if (!_printing) return;
    setState(() {
      _cancelPrint = true;
      _printStatus = 'Annulation…';
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Aperçu et Paramètres"),
        elevation: 1,
        actions: [
          IconButton(
            tooltip: "Paramètres d'impression",
            icon: Icon(_showPrintSettings ? Icons.settings : Icons.settings_outlined),
            onPressed: () => setState(() => _showPrintSettings = !_showPrintSettings),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _buildAcrobatToolbar(theme),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _buildPdfViewer(theme)),
                if (_showPrintSettings) _buildPrintSettingsPanel(theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAcrobatToolbar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: theme.cardColor,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_up), 
            onPressed: _currentPage > 1 ? _previousPage : null,
          ),
          Text("$_currentPage / ${_totalPages > 0 ? _totalPages : '...'}"),
          IconButton(
            icon: const Icon(Icons.keyboard_arrow_down), 
            onPressed: _currentPage < _totalPages ? _nextPage : null,
          ),
        ],
      ),
    );
  }

  Widget _buildPdfViewer(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.all(16),
      child: Stack(
        children: [
          _filteredPdfBytes != null
              ? SfPdfViewer.memory(
                  _filteredPdfBytes!,
                  key: ValueKey(_filteredPdfBytes.hashCode), // Force l'actualisation
                  controller: _pdfViewerController,
                  initialZoomLevel: 1.0,
                  maxZoomLevel: 10.0,
                  onDocumentLoaded: _onPdfLoaded,
                  onPageChanged: (details) {
                    setState(() {
                      _currentPage = details.newPageNumber;
                      _currentSourcePage = details.newPageNumber;
                    });
                  },
                )
              : SfPdfViewer.file(
                  File(widget.pdfPath),
                  controller: _pdfViewerController,
                  initialZoomLevel: 1.0,
                  maxZoomLevel: 10.0,
                  onDocumentLoaded: _onPdfLoaded,
                  onPageChanged: (details) {
                    setState(() {
                      _currentPage = details.newPageNumber;
                      _currentSourcePage = details.newPageNumber;
                    });
                  },
                ),
          
          if (_isUpdatingPreview)
            Container(
              color: Colors.black.withValues(alpha: 0.15),
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );
  }

  void _onPdfLoaded(PdfDocumentLoadedDetails details) {
    setState(() {
      _totalPages = details.document.pages.count;
      // Ne définit la longueur maximale qu'au premier chargement complet
      if (_originalTotalPages == 0 && _filteredPdfBytes == null) {
        _originalTotalPages = _totalPages;
      }
    });
  }

  Widget _buildPrintSettingsPanel(ThemeData theme) {
    Color statusColor = Colors.grey;
    IconData statusIcon = Icons.help_outline;
    
    String currentStatus = _currentPhysicalStatus;
    bool isChecking = _currentIsChecking;
    
    if (currentStatus.contains("Prête")) {
      statusColor = Colors.green;
      statusIcon = Icons.check_circle;
    } else if (currentStatus.contains("éteinte") || currentStatus.contains("Erreur") || currentStatus.contains("Bourrage")) {
      statusColor = Colors.red;
      statusIcon = Icons.error;
    }

    return Container(
      width: 320, 
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(left: BorderSide(color: theme.dividerColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.3),
            child: Text("Impression", style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          ),
          
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildSectionTitle(theme, "Imprimante", Icons.print),
                
                if (_isLoadingPrinters)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  DropdownButtonFormField<Printer>(
                    initialValue: _selectedPrinter,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(), 
                      isDense: true,
                    ),
                    isExpanded: true, 
                    items: _printers.map((Printer printer) {
                      String itemStatus = _printerStatuses[printer.name] ?? "Vérification...";
                      bool itemChecking = _isCheckingStatusMap[printer.name] ?? false;
                      Color itemColor = Colors.grey;
                      
                      if (itemStatus.contains("Prête")) {
                        itemColor = Colors.green;
                      } else if (itemStatus.contains("éteinte") || itemStatus.contains("Erreur") || itemStatus.contains("Bourrage")) {
                        itemColor = Colors.red;
                      }

                      return DropdownMenuItem<Printer>(
                        value: printer,
                        child: Row(
                          children: [
                            Tooltip(
                              message: itemChecking ? "Vérification..." : itemStatus,
                              child: itemChecking 
                                ? const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2))
                                : Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: itemColor,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: itemColor.withValues(alpha: 0.4),
                                          blurRadius: 4,
                                          spreadRadius: 1,
                                        )
                                      ]
                                    ),
                                  ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(printer.name, overflow: TextOverflow.ellipsis)),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      setState(() => _selectedPrinter = val);
                      if (val != null) {
                        _checkStatusForPrinter(val.name);
                      }
                    },
                  ),
                  
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: statusColor.withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      children: [
                        if (isChecking)
                          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        else
                          Icon(statusIcon, size: 18, color: statusColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            currentStatus,
                            style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                        if (!isChecking && _selectedPrinter != null)
                          InkWell(
                            onTap: () => _checkStatusForPrinter(_selectedPrinter!.name),
                            child: Icon(Icons.refresh, size: 16, color: theme.disabledColor),
                          )
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                _buildSectionTitle(theme, "Pages à imprimer", Icons.file_copy_outlined),
                DropdownButtonFormField<String>(
                  initialValue: _printPageRange,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                  items: ['Toutes', 'Page actuelle', 'Personnalisé'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (val) {
                    setState(() {
                      _printPageRange = val!;
                      if (_printPageRange == 'Page actuelle') {
                        _customPageRangeController.text = _currentPage.toString();
                      } else if (_printPageRange == 'Toutes') {
                        _customPageRangeController.clear();
                      }
                    });
                    _applyPageFilter();
                  },
                ),
                
                if (_printPageRange == 'Personnalisé') ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _customPageRangeController,
                    decoration: InputDecoration(
                      labelText: "Ex: 1-5, 8, 11",
                      border: const OutlineInputBorder(),
                      isDense: true,
                      prefixIcon: const Icon(Icons.numbers, size: 18),
                      errorText: _pageRangeError,
                      errorMaxLines: 2, 
                    ),
                    keyboardType: TextInputType.text,
                    onChanged: _onCustomRangeChanged,
                  ),
                ] else if (_printPageRange == 'Page actuelle') ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(left: 4.0),
                    child: Text(
                      "Seule la page affichée sera imprimée.",
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.secondary,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                _buildSectionTitle(theme, "Couleur", Icons.color_lens_outlined),
                DropdownButtonFormField<String>(
                  initialValue: _printColorMode,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                  items: ['Couleur', 'Noir et blanc'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (val) => setState(() => _printColorMode = val!),
                ),

                const SizedBox(height: 20),
                  
                _buildSectionTitle(theme, "Mise en page", Icons.crop_portrait),
                DropdownButtonFormField<String>(
                  initialValue: _printOrientation,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true, labelText: "Orientation"),
                  items: ['Portrait', 'Paysage'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (val) => setState(() => _printOrientation = val!),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _paperFormat,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true, labelText: "Format de papier"),
                  items: ['A4', 'A3', 'Letter', 'Legal'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (val) => setState(() => _paperFormat = val!),
                ),

                const SizedBox(height: 20),

                _buildSectionTitle(theme, "Qualité d'impression", Icons.high_quality),
                DropdownButtonFormField<String>(
                  initialValue: _printQuality,
                  decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
                  items: ['Brouillon', 'Bonne qualité', 'Haute qualité'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                  onChanged: (val) => setState(() => _printQuality = val!),
                ),
              ],
            ),
          ),

          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_printing) ...[
                  LinearProgressIndicator(
                    value: _printProgress > 0 ? _printProgress.clamp(0.0, 1.0).toDouble() : null,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: Text(_printStatus, maxLines: 2, overflow: TextOverflow.ellipsis)),
                      TextButton.icon(
                        onPressed: _cancelPrinting,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('Annuler'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        icon: const Icon(Icons.print),
                        label: const Text("Imprimer"),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: (!currentStatus.contains("Prête") || isChecking) ? Colors.grey : theme.colorScheme.primary,
                        ),
                        onPressed: (_printing || isChecking || !currentStatus.contains("Prête") || _pageRangeError != null) 
                            ? null 
                            : _printPdf,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.close),
                        label: const Text("Annuler"),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: (_printing || _pageRangeError != null) ? null : _printViaSystem,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                    ),
                    child: Text(
                      "Impression système",
                      style: TextStyle(
                        fontSize: 13,
                        decoration: TextDecoration.underline,
                        color: _pageRangeError != null ? theme.disabledColor : theme.colorScheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildSectionTitle(ThemeData theme, String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

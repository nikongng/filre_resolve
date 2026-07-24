import 'dart:io';
import 'dart:typed_data';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../services/ocr_service.dart';
import '../services/scan_models.dart';
import '../services/scanner_service.dart';
import 'camera_capture_screen.dart';

enum ScannerStage { source, crop, review }

const List<String> _filterOptions = [
  'Original',
  'Magic',
  'Niveaux de gris',
  'N&B',
  'Améliorer',
];

class ScannerScreen extends StatelessWidget {
  const ScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => ScannerViewModel(),
      child: const _ScannerScreenBody(),
    );
  }
}

class ScannerViewModel extends ChangeNotifier {
  ScannerViewModel({ScannerService? service}) : service = service ?? ScannerService();

  final ScannerService service;
  final ImagePicker _imagePicker = ImagePicker();

  final List<Uint8List> sourceImages = [];
  final List<Uint8List> baseImages = [];
  final List<Uint8List> scannedImages = [];
  DocumentCorners? detectedCorners;
  final List<DocumentCorners?> detectedCornersPerPage = [];
  final OcrService _ocrService = OcrService();
  Size? sourceImageSize;
  int progressIndex = 0;
  int progressTotal = 0;
  bool cancelRequested = false;
  bool ocrBusy = false;
  String? ocrText;
  bool hasManualCropAdjustments = false;

  ScannerStage stage = ScannerStage.source;
  int selectedPage = 0;
  bool busy = false;
  bool dragging = false;
  String filter = 'Original';
  double brightness = 0;
  double contrast = 1;
  double left = 0.06;
  double top = 0.06;
  double right = 0.94;
  double bottom = 0.94;
  String? errorMessage;

  bool get isMobile => Platform.isAndroid || Platform.isIOS;
  bool get hasImages => sourceImages.isNotEmpty;

  // Detection options
  bool smoothingEnabled = true;
  bool autoCaptureEnabled = true;
  double autoCaptureConfidenceThreshold = 0.8;
  double lastDetectionConfidence = 0.0;

  void setSmoothingEnabled(bool v) {
    smoothingEnabled = v;
    notifyListeners();
  }

  void setAutoCaptureEnabled(bool v) {
    autoCaptureEnabled = v;
    notifyListeners();
  }

  void setAutoCaptureConfidenceThreshold(double v) {
    autoCaptureConfidenceThreshold = v;
    notifyListeners();
  }

  void setDragging(bool value) {
    dragging = value;
    notifyListeners();
  }

  Future<void> pickUpload(BuildContext context) async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'bmp', 'heic', 'heif', 'pdf'],
    );
    final path = result?.files.single.path;
    if (path != null) {
      await _loadFile(File(path), context);
    }
  }

  Future<void> takePhoto(BuildContext context) async {
    // Use live camera preview on mobile with auto-capture
    if (isMobile) {
      final bytes = await Navigator.of(context).push<Uint8List?>(
        MaterialPageRoute(builder: (_) => CameraCaptureScreen(smoothing: smoothingEnabled, confidenceThreshold: autoCaptureConfidenceThreshold)),
      );
      if (bytes != null) {
        final tmp = await getTemporaryDirectory();
        final file = File('${tmp.path}/capture_${DateTime.now().millisecondsSinceEpoch}.jpg');
        await file.writeAsBytes(bytes);
        await _loadFile(file, context);
      }
      return;
    }

    final picked = await _imagePicker.pickImage(source: ImageSource.camera);
    if (picked != null) await _loadFile(File(picked.path), context);
  }

  Future<void> _loadFile(File file, BuildContext context) async {
    if (!await file.exists()) return;
    _setBusy(true);
    try {
      final isPdf = file.path.toLowerCase().endsWith('.pdf');
      if (isPdf) {
        sourceImages.clear();
        detectedCorners = null;
        detectedCornersPerPage.clear();
        sourceImageSize = null;
        progressIndex = 0;
        progressTotal = 0;
        cancelRequested = false;
        _setBusy(true);
        await service.processPdfPagesWithDetection(file, onPage: (index, bytes) async {
          if (cancelRequested) return;
          sourceImages.add(bytes);
          // keep a slot for detection results
          detectedCornersPerPage.add(null);
          progressTotal = (sourceImages.length);
          if (sourceImageSize == null) sourceImageSize = _decodeImageSize(bytes);
          progressIndex = sourceImages.length;
          notifyListeners();
        }, onDetection: (corners, pageIndex) {
          // pageIndex is 1-based
          final idx = pageIndex - 1;
          if (idx >= 0) {
            // ensure list long enough
            while (detectedCornersPerPage.length <= idx) detectedCornersPerPage.add(null);
            detectedCornersPerPage[idx] = corners;
            // if current page, apply crop
            if (idx == selectedPage && corners != null) {
              detectedCorners = corners;
              _setCropFromCorners(corners);
              notifyListeners();
            }
          }
        });
        // if no per-page detection applied, try to pick first available
        if (detectedCornersPerPage.isNotEmpty) {
          final first = detectedCornersPerPage.firstWhere((c) => c != null, orElse: () => detectedCornersPerPage[0]);
          detectedCorners = first;
        }
        if (sourceImages.isEmpty) throw StateError('Aucune page détectée');
      } else {
        final fileBytes = await file.readAsBytes();
        final bytesForProcessing = await _downscaleIfNeeded(fileBytes);
        final scanResult = await service.enhanceAndCropWithDetection(bytesForProcessing, smoothDetection: smoothingEnabled);
        sourceImages
          ..clear()
          ..add(fileBytes);
        detectedCorners = scanResult.corners;
        lastDetectionConfidence = scanResult.cornersConfidence ?? 0.0;
        sourceImageSize = scanResult.corners != null
            ? Size(scanResult.corners!.imageWidth.toDouble(), scanResult.corners!.imageHeight.toDouble())
            : _decodeImageSize(fileBytes);
        if (detectedCorners != null) {
          _setCropFromCorners(detectedCorners!);
          if (autoCaptureEnabled && lastDetectionConfidence >= autoCaptureConfidenceThreshold) {
            await cropAndOpenEditor();
          }
        }
      }
      selectedPage = 0;
      if (detectedCorners == null) {
        left = 0.06;
        top = 0.06;
        right = 0.94;
        bottom = 0.94;
      }
      hasManualCropAdjustments = false;
      stage = ScannerStage.crop;
      errorMessage = null;
      notifyListeners();
    } catch (error) {
      errorMessage = 'Impossible de charger le fichier : $error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage!)));
    } finally {
      _setBusy(false);
      progressIndex = 0;
      progressTotal = 0;
      cancelRequested = false;
    }
  }

  Size _decodeImageSize(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    return decoded == null ? const Size(1, 1) : Size(decoded.width.toDouble(), decoded.height.toDouble());
  }

  Future<Uint8List> _downscaleIfNeeded(Uint8List bytes, {int maxPixels = 12000000}) async {
    return await Isolate.run(() {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return bytes;
      final pixels = decoded.width * decoded.height;
      if (pixels <= maxPixels) return bytes;
      final scale = math.sqrt(maxPixels / pixels);
      final targetW = (decoded.width * scale).round();
      final targetH = (decoded.height * scale).round();
      final resized = img.copyResize(decoded, width: targetW, height: targetH);
      return Uint8List.fromList(img.encodeJpg(resized, quality: 90));
    });
  }

  Future<void> cropAndOpenEditor() async {
    if (sourceImages.isEmpty) return;
    _setBusy(true);
    try {
      baseImages.clear();
      scannedImages.clear();
      progressIndex = 0;
      progressTotal = sourceImages.length;
      cancelRequested = false;
      for (var index = 0; index < sourceImages.length; index++) {
        if (cancelRequested) break;
        final raw = index == 0
            ? await service.cropToBounds(
                sourceImages[index],
                left: left,
                top: top,
                right: right,
                bottom: bottom,
              )
            : sourceImages[index];
        final rawForProcessing = await _downscaleIfNeeded(raw);
        final processed = await service.enhanceAndCrop(rawForProcessing);
        baseImages.add(processed);
        scannedImages.add(processed);
        progressIndex = index + 1;
        notifyListeners();
      }
      stage = ScannerStage.review;
      selectedPage = 0;
      notifyListeners();
    } catch (error) {
      errorMessage = 'Impossible de recadrer l’image : $error';
      notifyListeners();
    } finally {
      _setBusy(false);
      progressIndex = 0;
      progressTotal = 0;
      cancelRequested = false;
    }
  }

  Future<void> applyFilter() async {
    if (baseImages.isEmpty) return;
    _setBusy(true);
    try {
      scannedImages.clear();
      progressIndex = 0;
      progressTotal = baseImages.length;
      cancelRequested = false;
      for (var i = 0; i < baseImages.length; i++) {
        if (cancelRequested) break;
        final image = baseImages[i];
        final out = await service.applyFilter(
          image,
          filter,
          brightness: brightness,
          contrast: contrast,
        );
        scannedImages.add(out);
        progressIndex = i + 1;
        notifyListeners();
      }
      notifyListeners();
    } catch (error) {
      errorMessage = 'Impossible d’appliquer le filtre : $error';
      notifyListeners();
    } finally {
      _setBusy(false);
      progressIndex = 0;
      progressTotal = 0;
      cancelRequested = false;
    }
  }

  void cancelProcessing() {
    cancelRequested = true;
    _setBusy(false);
    notifyListeners();
  }

  Future<void> downloadPdf(BuildContext context) async {
    if (scannedImages.isEmpty) return;
    _setBusy(true);
    try {
      final path = await service.saveImagesAsFormat(scannedImages, 'PDF');
      if (path == null) {
        errorMessage = 'Export impossible.';
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('PDF créé avec succès.\n$path')));
        errorMessage = null;
      }
      notifyListeners();
    } catch (error) {
      errorMessage = 'Impossible d’exporter le PDF : $error';
      notifyListeners();
    } finally {
      _setBusy(false);
    }
  }

  void reset() {
    stage = ScannerStage.source;
    sourceImages.clear();
    baseImages.clear();
    scannedImages.clear();
    detectedCorners = null;
    sourceImageSize = null;
    selectedPage = 0;
    filter = 'Original';
    brightness = 0;
    contrast = 1;
    left = 0.06;
    top = 0.06;
    right = 0.94;
    bottom = 0.94;
    errorMessage = null;
    notifyListeners();
  }

  void setFilter(String value) {
    filter = value;
    notifyListeners();
  }

  void adjustCropFull() {
    if (detectedCorners != null) {
      _setCropFromCorners(detectedCorners!);
    } else {
      left = 0.06;
      top = 0.06;
      right = 0.94;
      bottom = 0.94;
    }
    hasManualCropAdjustments = false;
    notifyListeners();
  }

  void setCropHandle(String handle, Offset delta, Size size) {
    hasManualCropAdjustments = true;
    final dx = delta.dx / size.width;
    final dy = delta.dy / size.height;
    if (handle == 'tl') {
      left = (left + dx).clamp(0.01, right - 0.05).toDouble();
      top = (top + dy).clamp(0.01, bottom - 0.05).toDouble();
    } else if (handle == 'tr') {
      right = (right + dx).clamp(left + 0.05, 0.99).toDouble();
      top = (top + dy).clamp(0.01, bottom - 0.05).toDouble();
    } else if (handle == 'bl') {
      left = (left + dx).clamp(0.01, right - 0.05).toDouble();
      bottom = (bottom + dy).clamp(top + 0.05, 0.99).toDouble();
    } else {
      right = (right + dx).clamp(left + 0.05, 0.99).toDouble();
      bottom = (bottom + dy).clamp(top + 0.05, 0.99).toDouble();
    }
    notifyListeners();
  }

  Future<void> applyAutoCrop() async {
    if (sourceImages.isEmpty) return;
    if (selectedPage >= 0 && selectedPage < detectedCornersPerPage.length) {
      final corners = detectedCornersPerPage[selectedPage] ?? detectedCorners;
      if (corners != null) {
        detectedCorners = corners;
        _setCropFromCorners(corners);
      }
    } else if (detectedCorners != null) {
      _setCropFromCorners(detectedCorners!);
    }
    hasManualCropAdjustments = false;
    notifyListeners();
  }

  Future<void> extractText(BuildContext context) async {
    if (scannedImages.isEmpty) return;
    ocrBusy = true;
    notifyListeners();
    try {
      final tempDir = await getTemporaryDirectory();
      final tempFile = File(p.join(tempDir.path, 'ocr_scan_${DateTime.now().millisecondsSinceEpoch}.png'));
      await tempFile.writeAsBytes(scannedImages[selectedPage]);
      final text = await _ocrService.extractText(tempFile.path);
      ocrText = text ?? 'Aucun texte reconnu.';
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Résultat OCR'),
          content: SingleChildScrollView(child: Text(ocrText!)),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer'))],
        ),
      );
    } catch (error) {
      errorMessage = 'OCR impossible : $error';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorMessage!)));
    } finally {
      ocrBusy = false;
      notifyListeners();
    }
  }

  void setSelectedPage(int index) {
    selectedPage = index;
    // apply detected corners for the selected page if available
    if (selectedPage >= 0 && selectedPage < detectedCornersPerPage.length) {
      final corners = detectedCornersPerPage[selectedPage];
      detectedCorners = corners;
      if (corners != null) {
        _setCropFromCorners(corners);
      } else {
        left = 0.06;
        top = 0.06;
        right = 0.94;
        bottom = 0.94;
      }
    } else {
      detectedCorners = null;
    }
    notifyListeners();
  }

  void _setCropFromCorners(DocumentCorners corners) {
    final w = corners.imageWidth.toDouble();
    final h = corners.imageHeight.toDouble();
    final xs = [corners.topLeft.x, corners.topRight.x, corners.bottomRight.x, corners.bottomLeft.x];
    final ys = [corners.topLeft.y, corners.topRight.y, corners.bottomRight.y, corners.bottomLeft.y];
    final minX = xs.reduce((a, b) => a < b ? a : b);
    final maxX = xs.reduce((a, b) => a > b ? a : b);
    final minY = ys.reduce((a, b) => a < b ? a : b);
    final maxY = ys.reduce((a, b) => a > b ? a : b);
    final marginX = (maxX - minX) * 0.03; // small padding
    final marginY = (maxY - minY) * 0.03;
    final l = ((minX - marginX) / w).clamp(0.01, 0.95);
    final t = ((minY - marginY) / h).clamp(0.01, 0.95);
    final r = ((maxX + marginX) / w).clamp(0.05, 0.99);
    final b = ((maxY + marginY) / h).clamp(0.05, 0.99);
    // ensure minimum size
    final minWidth = 0.05;
    final minHeight = 0.05;
    if (r - l < minWidth) {
      final center = (l + r) / 2;
      final half = minWidth / 2;
      left = (center - half).clamp(0.01, 0.99 - minWidth);
      right = left + minWidth;
    } else {
      left = l.toDouble();
      right = r.toDouble();
    }
    if (b - t < minHeight) {
      final center = (t + b) / 2;
      final half = minHeight / 2;
      top = (center - half).clamp(0.01, 0.99 - minHeight);
      bottom = top + minHeight;
    } else {
      top = t.toDouble();
      bottom = b.toDouble();
    }
  }

  void _setBusy(bool value) {
    busy = value;
    notifyListeners();
  }

  List<Offset> _normalizedCorners(DocumentCorners corners) {
    final width = corners.imageWidth.toDouble();
    final height = corners.imageHeight.toDouble();
    return [
      Offset(corners.topLeft.x / width, corners.topLeft.y / height),
      Offset(corners.topRight.x / width, corners.topRight.y / height),
      Offset(corners.bottomRight.x / width, corners.bottomRight.y / height),
      Offset(corners.bottomLeft.x / width, corners.bottomLeft.y / height),
    ];
  }
}

class _ScannerScreenBody extends StatelessWidget {
  const _ScannerScreenBody({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ScannerViewModel>(builder: (context, model, child) {
      return Scaffold(
        appBar: model.stage == ScannerStage.source ? AppBar(title: const Text('Scanner')) : null,
        body: DropTarget(
          onDragEntered: (_) => model.setDragging(true),
          onDragExited: (_) => model.setDragging(false),
          onDragDone: (details) {
            model.setDragging(false);
            if (details.files.isNotEmpty) {
              model.pickUpload(context);
            }
          },
          child: model.stage == ScannerStage.source
              ? _buildSource(context, model)
              : model.stage == ScannerStage.crop
                  ? _buildCrop(context, model)
                  : _buildReview(context, model),
        ),
      );
    });
  }

  Widget _buildSource(BuildContext context, ScannerViewModel model) {
    final colors = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        LayoutBuilder(builder: (context, constraints) {
          final cards = [
            _actionCard(
              context,
              icon: Icons.upload_file,
              title: 'Importer un document',
              subtitle: 'JPG, PNG, WebP, PDF',
              onTap: model.busy ? null : () => model.pickUpload(context),
            ),
            _actionCard(
              context,
              icon: Icons.camera_alt,
              title: 'Capturer avec la caméra',
              subtitle: model.isMobile ? 'Appareil photo mobile' : 'Disponible sur mobile',
              onTap: model.busy || !model.isMobile ? null : () => model.takePhoto(context),
            ),
          ];
          return Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: model.dragging ? colors.primaryContainer : colors.surfaceVariant,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: model.dragging ? colors.primary : colors.outlineVariant),
            ),
            child: constraints.maxWidth < 700
                ? Column(children: [cards[0], const SizedBox(height: 16), cards[1]])
                : Row(children: [Expanded(child: cards[0]), const SizedBox(width: 16), Expanded(child: cards[1])]),
          );
        }),
        const SizedBox(height: 28),
        if (model.isMobile) ...[
          _buildCaptureGuide(context),
          const SizedBox(height: 28),
        ],
        _buildInstructionSteps(context),
        _buildDetectionOptions(context),
        if (model.busy) ...[
          const SizedBox(height: 20),
          const CircularProgressIndicator(),
        ],
      ]),
    );
  }

  Widget _buildCaptureGuide(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: AspectRatio(
        aspectRatio: 10 / 16,
        child: Stack(children: [
          Container(color: colors.surface),
          Center(
            child: FractionallySizedBox(
              widthFactor: 0.72,
              heightFactor: 0.72,
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: colors.primary, width: 3),
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 24,
            child: Column(children: [
              Text('Place ton document dans le cadre.', style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13)),
              const SizedBox(height: 6),
              Text('Appuie ensuite sur “Capturer avec la caméra”.', style: TextStyle(color: colors.onSurfaceVariant, fontSize: 13)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _buildInstructionSteps(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final steps = [
      ('1. Capture', 'Prends ta photo ou importe ton document.'),
      ('2. Recadrage', 'Ajuste le contour automatiquement détecté.'),
      ('3. Finaliser', 'Applique un filtre puis exporte en PDF.'),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      return constraints.maxWidth < 700
          ? Column(children: steps.map((step) => _stepCard(step.$1, step.$2, colors)).toList())
          : Row(children: steps.map((step) => Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _stepCard(step.$1, step.$2, colors)))).toList());
    });
  }

  Widget _buildDetectionOptions(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Consumer<ScannerViewModel>(builder: (context, model, child) {
      return Container(
        margin: const EdgeInsets.only(top: 12, bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Column(children: [
          SwitchListTile(
            title: const Text('Smoothing (stabiliser la détection)'),
            value: model.smoothingEnabled,
            onChanged: (v) => model.setSmoothingEnabled(v),
          ),
          SwitchListTile(
            title: const Text('Auto-capture quand confiance élevée'),
            value: model.autoCaptureEnabled,
            onChanged: (v) => model.setAutoCaptureEnabled(v),
          ),
          Row(children: [
            const SizedBox(width: 8),
            const Text('Seuil confiance'),
            Expanded(
              child: Slider(
                value: model.autoCaptureConfidenceThreshold,
                min: 0,
                max: 1,
                divisions: 20,
                label: model.autoCaptureConfidenceThreshold.toStringAsFixed(2),
                onChanged: (v) => model.setAutoCaptureConfidenceThreshold(v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: Text('${(model.lastDetectionConfidence * 100).toStringAsFixed(0)}%'),
            ),
          ])
        ]),
      );
    });
  }

  Widget _actionCard(BuildContext context, {required IconData icon, required String title, required String subtitle, required VoidCallback? onTap}) {
    final colors = Theme.of(context).colorScheme;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 190,
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: onTap != null ? colors.outlineVariant : colors.surfaceVariant, width: 1.4),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            CircleAvatar(radius: 25, backgroundColor: colors.primaryContainer, child: Icon(icon, color: colors.primary, size: 28)),
            const SizedBox(height: 18),
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Text(subtitle, style: TextStyle(color: colors.onSurfaceVariant), textAlign: TextAlign.center),
          ]),
        ),
      ),
    );
  }

  Widget _stepCard(String title, String description, ColorScheme colors) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          Text(description, style: TextStyle(color: colors.onSurfaceVariant, height: 1.5)),
        ]),
      ),
    );
  }

  Widget _buildCrop(BuildContext context, ScannerViewModel model) {
    final colors = Theme.of(context).colorScheme;
    return Column(children: [
      AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(onPressed: model.reset, icon: const Icon(Icons.arrow_back)),
        title: const Text('Recadrage intelligent'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: model.selectedPage > 0 ? () => model.setSelectedPage(model.selectedPage - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            onPressed: model.selectedPage < model.sourceImages.length - 1 ? () => model.setSelectedPage(model.selectedPage + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
          TextButton(onPressed: model.busy ? null : model.applyAutoCrop, child: const Text('Auto')),
          TextButton(onPressed: model.adjustCropFull, child: const Text('Ajuster')),
          const SizedBox(width: 8),
          FilledButton(onPressed: model.busy ? null : model.cropAndOpenEditor, child: const Text('Suivant')),
          const SizedBox(width: 12),
        ],
      ),
      Expanded(
        child: LayoutBuilder(builder: (context, constraints) {
          final imageBytes = model.sourceImages[model.selectedPage];
          final imageSize = model.sourceImageSize ?? const Size(1, 1);
          final containerSize = Size(constraints.maxWidth - 32, constraints.maxHeight - 32);
          final fitted = applyBoxFit(BoxFit.contain, imageSize, containerSize);
          final destSize = fitted.destination;
          final dx = (constraints.maxWidth - destSize.width) / 2;
          final dy = (constraints.maxHeight - destSize.height) / 2;
          final imageRect = Rect.fromLTWH(dx + 16, dy + 16, destSize.width, destSize.height);

          final cornersOverlay = model.detectedCorners != null ? model._normalizedCorners(model.detectedCorners!) : null;
          return Stack(fit: StackFit.expand, children: [
            Padding(padding: const EdgeInsets.all(16), child: FittedBox(fit: BoxFit.contain, alignment: Alignment.center, child: Image.memory(imageBytes))),
            Positioned.fromRect(
                rect: imageRect,
                child: CustomPaint(size: Size(imageRect.width, imageRect.height), painter: _CropOverlayPainter(model.left, model.top, model.right, model.bottom, colors.primary))),
            if (cornersOverlay != null)
              Positioned.fromRect(
                rect: imageRect,
                child: CustomPaint(size: Size(imageRect.width, imageRect.height), painter: _DetectionOverlayPainter(cornersOverlay, colors.secondary)),
              ),
            ..._buildCropHandles(context, model, imageRect),
          ]);
        }),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Ajuste les coins pour cadrer ton document.', style: TextStyle(color: colors.onSurfaceVariant)),
          Text('Page ${model.selectedPage + 1}/${model.sourceImages.length}', style: TextStyle(color: colors.primary)),
        ]),
      ),
      if (model.progressTotal > 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(children: [
            Expanded(child: LinearProgressIndicator(value: model.progressTotal > 0 ? model.progressIndex / model.progressTotal : null)),
            const SizedBox(width: 12),
            OutlinedButton(onPressed: model.cancelRequested ? null : model.cancelProcessing, child: const Text('Annuler')),
          ]),
        ),
      if (model.busy) const Padding(padding: EdgeInsets.only(bottom: 16), child: CircularProgressIndicator()),
    ]);
  }

  List<Widget> _buildCropHandles(BuildContext context, ScannerViewModel model, Rect imageRect) {
    Widget handle(String name, double x, double y) {
      final left = imageRect.left + x * imageRect.width - 18;
      final top = imageRect.top + y * imageRect.height - 18;
      return Positioned(
        left: left,
        top: top,
        child: GestureDetector(
          onPanUpdate: (details) => model.setCropHandle(name, details.delta, imageRect.size),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
      );
    }

    return [
      handle('tl', model.left, model.top),
      handle('tr', model.right, model.top),
      handle('bl', model.left, model.bottom),
      handle('br', model.right, model.bottom),
    ];
  }

  Widget _buildReview(BuildContext context, ScannerViewModel model) {
    final colors = Theme.of(context).colorScheme;
    return Column(children: [
      AppBar(
        automaticallyImplyLeading: false,
        leading: IconButton(onPressed: model.reset, icon: const Icon(Icons.arrow_back)),
        title: const Text('Finaliser le scan'),
        centerTitle: true,
      ),
      _buildFilterBar(context, model),
      Expanded(child: Row(children: [
        SizedBox(width: 220, child: _buildThumbnails(model)),
        Expanded(
            child: Center(
                child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: model.busy
                        ? const CircularProgressIndicator()
                        : Image.memory(model.scannedImages[model.selectedPage], fit: BoxFit.contain))))
      ])),
      if (model.progressTotal > 0)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(children: [
            Expanded(child: LinearProgressIndicator(value: model.progressTotal > 0 ? model.progressIndex / model.progressTotal : null)),
            const SizedBox(width: 12),
            OutlinedButton(onPressed: model.cancelRequested ? null : model.cancelProcessing, child: const Text('Annuler')),
          ]),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(children: [
          Expanded(child: FilledButton.icon(onPressed: model.busy ? null : () => model.downloadPdf(context), icon: const Icon(Icons.save), label: const Text('Enregistrer en PDF'))),
          const SizedBox(width: 12),
          OutlinedButton.icon(onPressed: model.ocrBusy ? null : () => model.extractText(context), icon: const Icon(Icons.text_snippet), label: const Text('OCR')),
          const SizedBox(width: 12),
          OutlinedButton.icon(onPressed: model.busy ? null : model.reset, icon: const Icon(Icons.restart_alt), label: const Text('Recommencer')),
        ]),
      ),
    ]);
  }

  Widget _buildFilterBar(BuildContext context, ScannerViewModel model) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      elevation: 1,
      color: colors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final option in _filterOptions) _buildFilterChip(context, model, option),
            const SizedBox(width: 10),
            _buildFilterChip(context, model, 'Ajuster', icon: Icons.tune, onTap: () => _showAdjustDialog(context, model)),
          ]),
        ),
      ),
    );
  }

  Widget _buildFilterChip(BuildContext context, ScannerViewModel model, String title, {IconData? icon, VoidCallback? onTap}) {
    final colors = Theme.of(context).colorScheme;
    final selected = model.filter == title;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        onTap: onTap ?? () {
          model.setFilter(title);
          model.applyFilter();
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? colors.primaryContainer : colors.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(children: [
            if (icon != null) Icon(icon, size: 16, color: colors.onSurface),
            if (icon != null) const SizedBox(width: 6),
            Text(title, style: TextStyle(color: colors.onSurface)),
          ]),
        ),
      ),
    );
  }

  Widget _buildThumbnails(ScannerViewModel model) {
    return ListView.builder(
      itemCount: model.scannedImages.length,
      padding: const EdgeInsets.all(12),
      itemBuilder: (context, index) {
        final selected = index == model.selectedPage;
        return InkWell(
          onTap: () => model.setSelectedPage(index),
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              border: Border.all(color: selected ? Theme.of(context).colorScheme.primary : Colors.transparent, width: 2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Stack(children: [
              Image.memory(model.scannedImages[index], height: 220, width: double.infinity, fit: BoxFit.cover),
              Positioned(right: 8, bottom: 8, child: CircleAvatar(radius: 12, child: Text('${index + 1}', style: const TextStyle(fontSize: 11)))),
            ]),
          ),
        );
      },
    );
  }

  Future<void> _showAdjustDialog(BuildContext context, ScannerViewModel model) async {
    await showDialog<void>(
      context: context,
      builder: (context) {
        double brightness = model.brightness;
        double contrast = model.contrast;
        return AlertDialog(
          title: const Text('Ajuster l’image'),
          content: StatefulBuilder(builder: (context, setState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Luminosité'),
                Slider(value: brightness, min: -.2, max: .2, onChanged: (value) => setState(() => brightness = value)),
                const Text('Contraste'),
                Slider(value: contrast, min: .7, max: 1.5, onChanged: (value) => setState(() => contrast = value)),
              ],
            );
          }),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
            FilledButton(
              onPressed: () {
                model.brightness = brightness;
                model.contrast = contrast;
                Navigator.pop(context);
                model.applyFilter();
              },
              child: const Text('Appliquer'),
            ),
          ],
        );
      },
    );
  }
}

class _CropOverlayPainter extends CustomPainter {
  const _CropOverlayPainter(
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.color,
  );

  final double left;
  final double top;
  final double right;
  final double bottom;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2;
    final rect = Rect.fromLTRB(left * size.width, top * size.height, right * size.width, bottom * size.height);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) {
    return oldDelegate.left != left ||
        oldDelegate.top != top ||
        oldDelegate.right != right ||
        oldDelegate.bottom != bottom ||
        oldDelegate.color != color;
  }
}

class _DetectionOverlayPainter extends CustomPainter {
  const _DetectionOverlayPainter(this.points, this.color);

  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final paint = Paint()
      ..color = color.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final first = points[0];
    final path = Path()..moveTo(first.dx * size.width, first.dy * size.height);
    for (var i = 1; i < points.length; i++) {
      final point = points[i];
      path.lineTo(point.dx * size.width, point.dy * size.height);
    }
    path.close();
    canvas.drawPath(path, paint);

    final dotPaint = Paint()..color = color.withOpacity(0.95);
    for (final point in points) {
      canvas.drawCircle(Offset(point.dx * size.width, point.dy * size.height), 5, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionOverlayPainter oldDelegate) {
    if (oldDelegate.color != color || oldDelegate.points.length != points.length) return true;
    for (var i = 0; i < points.length; i++) {
      if (oldDelegate.points[i] != points[i]) return true;
    }
    return false;
  }
}
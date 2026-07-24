import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as px;

import '../database/db_helper.dart';
import '../models/history_item.dart';
import 'legacy_scan_pipeline.dart';
import 'opencv_scan_pipeline.dart';
import 'scan_models.dart';

typedef ScanPageHandler = Future<void> Function(int pageIndex, Uint8List bytes);

class ScannerService {
  final OpenCvScanPipeline _openCvPipeline = OpenCvScanPipeline();
  Future<List<Uint8List>> processPdf(
    File file, {
    String colorMode = 'Couleur',
    int dpi = 300,
  }) async {
    final images = <Uint8List>[];
    await processPdfPagesWithDetection(
      file,
      colorMode: colorMode,
      dpi: dpi,
      onPage: (_, bytes) async => images.add(bytes),
      onDetection: (_, _) {},
    );
    return images;
  }

  Future<void> processPdfPagesWithDetection(
    File file, {
    String colorMode = 'Couleur',
    int dpi = 300,
    required ScanPageHandler onPage,
    required void Function(DocumentCorners? corners, int pageIndex) onDetection,
  }) async {
    final document = await px.PdfDocument.openFile(file.path);
    try {
      for (var index = 1; index <= document.pagesCount; index++) {
        final page = await document.getPage(index);
        try {
          final dimensions = _renderDimensions(page.width, page.height, dpi);
          final rendered = await page.render(
            width: dimensions.$1,
            height: dimensions.$2,
            format: px.PdfPageImageFormat.png,
          );
          if (rendered != null) {
            final processed = await enhanceAndCropWithDetection(
              rendered.bytes,
              colorMode: colorMode,
            );
            onDetection(processed.corners, index);
            await onPage(index, processed.bytes);
          }
        } finally {
          await page.close();
        }
      }
    } finally {
      await document.close();
    }
  }

  Future<Uint8List> enhanceAndCrop(
    Uint8List bytes, {
    String colorMode = 'Couleur',
  }) async {
    return (await enhanceAndCropWithDetection(bytes, colorMode: colorMode)).bytes;
  }

  Future<ScanResult> enhanceAndCropWithDetection(
    Uint8List bytes, {
    String colorMode = 'Couleur',
    bool smoothDetection = true,
  }) async {
    try {
      final result = await _openCvPipeline.process(bytes, mode: colorMode, smoothDetection: smoothDetection);
      return ScanResult(
        bytes: result.bytes,
        engine: result.engine,
        corners: result.corners,
        cornersConfidence: result.cornersConfidence,
      );
    } catch (error) {
      final bytesOnly = await Isolate.run(
        () => LegacyScanPipeline().process(bytes, colorMode: colorMode),
      );
      return ScanResult(
        bytes: bytesOnly,
        engine: ScanEngine.legacy,
        corners: null,
        fallbackReason: error,
      );
    }
  }

  (double, double) _renderDimensions(double width, double height, int dpi) {
    final requestedWidth = width * dpi / 150;
    final requestedHeight = height * dpi / 150;
    const maxPixels = 12 * 1000 * 1000;
    final pixels = requestedWidth * requestedHeight;
    if (pixels <= maxPixels) return (requestedWidth, requestedHeight);
    final scale = math.sqrt(maxPixels / pixels);
    return (requestedWidth * scale, requestedHeight * scale);
  }

  Future<Uint8List> enhanceOnly(
    Uint8List bytes, {
    String colorMode = 'Couleur',
  }) async {
    return Isolate.run(
      () => LegacyScanPipeline().enhanceOnly(bytes, colorMode: colorMode),
    );
  }

  Future<Uint8List> applyFilter(
    Uint8List bytes,
    String filter, {
    double brightness = 0,
    double contrast = 1,
  }) async {
    if (filter == 'Original' && brightness == 0 && contrast == 1) return bytes;
    try {
      final mode = filter == 'Niveaux de gris'
          ? filter
          : filter == 'N&B'
          ? 'Noir et blanc'
          : 'Couleur';
      return await _openCvPipeline.enhanceOnly(
        bytes,
        mode: mode,
        brightness: brightness,
        contrast: contrast,
      );
    } catch (_) {
      return Isolate.run(
        () => LegacyScanPipeline().applyFilter(
          bytes,
          filter,
          brightness: brightness,
          contrast: contrast,
        ),
      );
    }
  }

  Future<Uint8List> cropToBounds(
    Uint8List bytes, {
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) async {
    return Isolate.run(
      () => LegacyScanPipeline().cropToBounds(
        bytes,
        left: left,
        top: top,
        right: right,
        bottom: bottom,
      ),
    );
  }

  Future<String?> saveImageBytesAsPdf(
    Uint8List bytes, {
    String pageFormat = 'A4',
  }) async {
    return saveImagesBytesAsPdf([bytes], pageFormat: pageFormat);
  }

  Future<String?> saveImagesBytesAsPdf(
    List<Uint8List> images, {
    String pageFormat = 'A4',
  }) async {
    try {
      final pdf = pw.Document();
      final baseFormat = switch (pageFormat) {
        'A5' => PdfPageFormat.a5,
        'Lettre' => PdfPageFormat.letter,
        _ => PdfPageFormat.a4,
      };
      for (final bytes in images) {
        final decoded = img.decodeImage(bytes);
        final image = pw.MemoryImage(bytes);
        final pageFormat = decoded == null
            ? baseFormat
            : decoded.width >= decoded.height
                ? baseFormat.landscape
                : baseFormat;
        pdf.addPage(
          pw.Page(
            pageFormat: pageFormat,
            margin: pw.EdgeInsets.zero,
            build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
          ),
        );
      }
      final outputDir = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final fileName = 'Scan_$timestamp.pdf';
      final outputFile = File(p.join(outputDir.path, fileName));
      await outputFile.writeAsBytes(await pdf.save());
      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputFile.path,
          operation: 'Scanner',
          date: DateTime.now(),
        ),
      );
      return outputFile.path;
    } catch (_) {
      return null;
    }
  }

  Future<String?> saveImagesAsFormat(
    List<Uint8List> images,
    String format, {
    String pageFormat = 'A4',
  }) async {
    if (format == 'PDF') {
      return saveImagesBytesAsPdf(images, pageFormat: pageFormat);
    }
    try {
      final outputDir = await getApplicationDocumentsDirectory();
      final extension = format.toLowerCase();
      String? firstPath;
      for (var index = 0; index < images.length; index++) {
        final name =
            'Scan_${DateTime.now().millisecondsSinceEpoch}_$index.$extension';
        final file = File(p.join(outputDir.path, name));
        final decoded = img.decodeImage(images[index]);
        if (decoded == null) continue;
        final bytes = extension == 'jpg'
            ? img.encodeJpg(decoded, quality: 98)
            : img.encodePng(decoded, level: 6);
        await file.writeAsBytes(bytes);
        firstPath ??= file.path;
      }
      if (firstPath != null) {
        await DatabaseHelper.instance.insertHistory(
          HistoryItem(
            title: p.basename(firstPath),
            path: firstPath,
            operation: 'Scanner',
            date: DateTime.now(),
          ),
        );
      }
      return firstPath;
    } catch (_) {
      return null;
    }
  }

  Future<String?> saveImageAsPdf(File imageFile) async {
    return saveImageBytesAsPdf(await imageFile.readAsBytes());
  }
}

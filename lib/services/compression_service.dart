import 'dart:io';
import 'dart:ui'; // Import requis pour définir la classe 'Rect'
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:pdfx/pdfx.dart' as px;
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';
import 'pdf_file_guard.dart';
import 'package:path/path.dart' as p;

class CompressionService {
  
  /// Compresse la structure et les flux de données d'un PDF de manière standard.
  /// Recommandé pour les documents textes/vectoriels (sans perte de qualité).
  Future<String?> compressPdf(String inputPath) async {
    try {
      await PdfFileGuard.ensureReadable(inputPath);
      final File file = File(inputPath);
      final Uint8List bytes = await file.readAsBytes();
      
      final PdfDocument document = PdfDocument(inputBytes: bytes);
      document.compressionLevel = PdfCompressionLevel.best;

      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Compressed_Std_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = p.join(appDocDir.path, fileName);
      
      final File outFile = File(outputPath);
      await outFile.writeAsBytes(await document.save());
      document.dispose();
      
      await _saveToHistory(fileName, outputPath, 'Compression Standard');
      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la compression standard : $e');
      return null;
    }
  }

  /// Compresse fortement un PDF (notamment scanné) en ré-échantillonnant 
  /// ses pages sous forme d'images hautement optimisées.
  /// Réduit radicalement la taille (jusqu'à 90% de gain sur les scans lourds).
  Future<String?> compressPdfAggressive(String inputPath) async {
    try {
      // 1. Ouverture du document source avec pdfx pour le rendu d'images
      final pxDoc = await px.PdfDocument.openFile(inputPath);
      final int pageCount = pxDoc.pagesCount;
      
      // 2. Création d'un nouveau document PDF compressé
      final PdfDocument outputDoc = PdfDocument();
      outputDoc.compressionLevel = PdfCompressionLevel.best;

      final Directory tempDir = await getTemporaryDirectory();

      for (int i = 1; i <= pageCount; i++) {
        final page = await pxDoc.getPage(i);
        
        // Rendu de la page en image à résolution optimisée (largeur max 1000px)
        final double ratio = 1000.0 / page.width; // Correction : 1000.0 (double)
        final pageImage = await page.render(
          width: 1000.0, // Correction : ajout de .0 pour forcer le type double
          height: (page.height * ratio).toDouble(), // Correction : .toDouble() au lieu de .toInt()
          format: px.PdfPageImageFormat.png, // Correction : PdfPageImageFormat au lieu de PdfPageFormat
        );

        if (pageImage != null) {
          // Traitement de l'image en arrière-plan (Isolate) pour ne pas bloquer l'UI
          final Uint8List optimizedJpgBytes = await compute(_optimizeImage, pageImage.bytes);
          
          // Ajout de la page optimisée dans le nouveau PDF
          final PdfPage newPage = outputDoc.pages.add();
          final PdfBitmap bitmap = PdfBitmap(optimizedJpgBytes);
          
          newPage.graphics.drawImage(
            bitmap,
            Rect.fromLTWH(0.0, 0.0, newPage.size.width, newPage.size.height), // Correction : 0.0 pour les positions
          );
        }
        await page.close();
      }
      await pxDoc.close();

      // 3. Sauvegarde du fichier final compressé
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Compressed_Extreme_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = p.join(appDocDir.path, fileName);
      
      final File outFile = File(outputPath);
      await outFile.writeAsBytes(await outputDoc.save());
      outputDoc.dispose();
      
      await _saveToHistory(fileName, outputPath, 'Compression Forte');
      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la compression agressive : $e');
      return null;
    }
  }

  /// Retire toute compression de la structure interne du PDF (Gonfle la taille).
  Future<String?> decompressPdf(String inputPath) async {
    try {
      await PdfFileGuard.ensureReadable(inputPath);
      final File file = File(inputPath);
      final Uint8List bytes = await file.readAsBytes();
      
      final PdfDocument document = PdfDocument(inputBytes: bytes);
      document.compressionLevel = PdfCompressionLevel.none;

      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Decompressed_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = p.join(appDocDir.path, fileName);
      
      final File outFile = File(outputPath);
      await outFile.writeAsBytes(await document.save());
      document.dispose();
      
      await _saveToHistory(fileName, outputPath, 'Décompression');
      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la décompression : $e');
      return null;
    }
  }

  /// Fonction d'optimisation d'image exécutée en Isolate.
  /// Re-compresse l'image de la page en JPEG (Qualité 50) pour détruire le poids inutile.
  static Uint8List _optimizeImage(Uint8List pngBytes) {
    final img.Image? image = img.decodeImage(pngBytes);
    if (image == null) return pngBytes;
    
    // Encodage en JPEG de qualité moyenne (excellent ratio poids/lisibilité)
    return Uint8List.fromList(img.encodeJpg(image, quality: 50));
  }

  /// Enregistrement automatique dans la base de données locale
  Future<void> _saveToHistory(String title, String path, String operation) async {
    await DatabaseHelper.instance.insertHistory(
      HistoryItem(
        title: title,
        path: path,
        operation: operation,
        date: DateTime.now(),
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';

class CompressionService {
  /// Compresse la structure et les flux de données d'un PDF.
  /// Note : Cette méthode locale est très efficace sur les PDF générés informatiquement 
  /// (texte, vecteurs) mais aura un impact limité sur les gros scans d'images (photos).
  Future<String?> compressPdf(String inputPath) async {
    try {
      final File file = File(inputPath);
      final Uint8List bytes = await file.readAsBytes();
      
      // Chargement du document PDF
      final PdfDocument document = PdfDocument(inputBytes: bytes);

      // Application du niveau de compression maximal
      document.compressionLevel = PdfCompressionLevel.best;

      // Détermination du dossier de sauvegarde
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Compressed_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = '${appDocDir.path}/$fileName';
      
      final File outFile = File(outputPath);
      
      // La compression s'applique réellement au moment du save()
      await outFile.writeAsBytes(await document.save());
      document.dispose();
      
      // Enregistrement de la compression effectuée
      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputPath,
          operation: 'Compression',
          date: DateTime.now(),
        ),
      );
      
      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la compression : $e');
      return null;
    }
  }
}
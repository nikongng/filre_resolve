import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';
import 'pdf_file_guard.dart';
import 'package:path/path.dart' as p;

class RotationService {
  /// Applique une rotation à toutes les pages du PDF
  /// [angle] doit être 90, 180 ou 270
  Future<String?> rotatePdf(String inputPath, int angle) async {
    try {
      await PdfFileGuard.ensureReadable(inputPath);
      final File file = File(inputPath);
      final Uint8List bytes = await file.readAsBytes();
      final PdfDocument document = PdfDocument(inputBytes: bytes);

      // Définition de l'angle de rotation
      PdfPageRotateAngle rotateAngle = PdfPageRotateAngle.rotateAngle0;
      if (angle == 90) {
        rotateAngle = PdfPageRotateAngle.rotateAngle90;
      } else if (angle == 180) rotateAngle = PdfPageRotateAngle.rotateAngle180;
      else if (angle == 270) rotateAngle = PdfPageRotateAngle.rotateAngle270;

      // Application de la rotation à chaque page
      for (int i = 0; i < document.pages.count; i++) {
        document.pages[i].rotation = rotateAngle;
      }

      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Rotated_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = p.join(appDocDir.path, fileName);
      
      final File outFile = File(outputPath);
      await outFile.writeAsBytes(await document.save());
      document.dispose();
      
      // Sauvegarde automatique dans l'historique de l'application
      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputPath,
          operation: 'Rotation PDF',
          date: DateTime.now(),
        ),
      );
      
      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la rotation : $e');
      return null;
    }
  }
}

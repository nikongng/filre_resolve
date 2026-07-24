import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';
import 'pdf_file_guard.dart';
import 'package:path/path.dart' as p;
import '../models/pdf_merge_page.dart';

class PdfService {
  /// Fusionne une liste de chemins de fichiers PDF en un seul fichier en local.
  /// Retourne le chemin du fichier fusionné, ou null en cas d'erreur.
  Future<String?> mergePdfs(List<String> filePaths) async {
    try {
      // 1. Création du document final vierge
      final PdfDocument finalDocument = PdfDocument();
      
      // 2. Traitement de chaque fichier sélectionné
      for (String path in filePaths) {
        await PdfFileGuard.ensureReadable(path);
        final File file = File(path);
        final Uint8List bytes = await file.readAsBytes();
        
        // Chargement du document actuel en mémoire
        final PdfDocument currentDoc = PdfDocument(inputBytes: bytes);
        
        // 3. Copie de chaque page vers le document final
        for (int i = 0; i < currentDoc.pages.count; i++) {
          final PdfTemplate template = currentDoc.pages[i].createTemplate();
          finalDocument.pages.add().graphics.drawPdfTemplate(template, const Offset(0, 0));
        }
        
        // Libération de la mémoire pour ce document
        currentDoc.dispose();
      }
      
      // 4. Détermination du dossier de sauvegarde local (Documents de l'app)
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Fusion_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = p.join(appDocDir.path, fileName);
      
      // 5. Sauvegarde du fichier final
      final File outFile = File(outputPath);
      await outFile.writeAsBytes(await finalDocument.save());
      
      finalDocument.dispose();
      
      // Sauvegarde automatique dans la base de données locale
      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputPath,
          operation: 'Fusion PDF',
          date: DateTime.now(),
        ),
      );
      
      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la fusion des PDF : $e');
      return null;
    }
  }

  Future<String?> mergePdfPages(List<PdfMergePage> pages) async {
    if (pages.isEmpty) return null;

    PdfDocument? finalDocument;
    try {
      finalDocument = PdfDocument();
      String? currentPath;
      PdfDocument? currentDocument;

      for (final entry in pages) {
        if (entry.path != currentPath) {
          currentDocument?.dispose();
          await PdfFileGuard.ensureReadable(entry.path);
          currentDocument = PdfDocument(
            inputBytes: await File(entry.path).readAsBytes(),
          );
          currentPath = entry.path;
      }

      final sourcePage = currentDocument!.pages[entry.pageNumber - 1];
      final sourceRotation = sourcePage.rotation.index * 90;
      final combinedRotation = (sourceRotation + entry.rotation) % 360;
      final rotation = switch (combinedRotation) {
        90 => PdfPageRotateAngle.rotateAngle90,
        180 => PdfPageRotateAngle.rotateAngle180,
        270 => PdfPageRotateAngle.rotateAngle270,
        _ => PdfPageRotateAngle.rotateAngle0,
      };
      final outputSection = finalDocument.sections!.add();
      final pageSettings = PdfPageSettings(sourcePage.size);
      pageSettings.rotate = rotation;
      outputSection.pageSettings = pageSettings;
      final outputPage = outputSection.pages.add();
      outputPage.graphics.drawPdfTemplate(
        sourcePage.createTemplate(),
        const Offset(0, 0),
      );
    }
      currentDocument?.dispose();

      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'Fusion_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final outputPath = p.join(directory.path, fileName);
      await File(outputPath).writeAsBytes(await finalDocument.save());
      finalDocument.dispose();

      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputPath,
          operation: 'Fusion PDF',
          date: DateTime.now(),
        ),
      );
      return outputPath;
    } catch (e) {
      finalDocument?.dispose();
      debugPrint('Erreur fusion pages : $e');
      return null;
    }
  }
}

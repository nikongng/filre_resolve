import 'dart:io';
import 'package:pdfx/pdfx.dart';
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';
import 'package:path/path.dart' as p;

class PdfToImageService {
  /// Convertit chaque page d'un PDF en image PNG.
  /// Retourne la liste des chemins vers les images générées.
  Future<List<String>> convertPdfToImages(String pdfPath) async {
    final List<String> generatedPaths = [];
    
    try {
      // 1. Ouverture du document PDF
      final document = await PdfDocument.openFile(pdfPath);
      final directory = await getApplicationDocumentsDirectory();

      // 2. Traitement page par page
      for (int i = 1; i <= document.pagesCount; i++) {
        final page = await document.getPage(i);
        
        // Rendu de la page en image (format PNG)
        // La résolution est augmentée pour une meilleure qualité
        final pageImage = await page.render(
          width: page.width * 2,
          height: page.height * 2,
          format: PdfPageImageFormat.png,
        );

        if (pageImage != null) {
          final file = File(p.join(directory.path, 'pdf_page_${DateTime.now().millisecondsSinceEpoch}_$i.png'));
          await file.writeAsBytes(pageImage.bytes);
          generatedPaths.add(file.path);
        }
        
        await page.close();
      }
      
      await document.close();
      
      // S'il y a des images produites, on stocke la première pour historique
      if (generatedPaths.isNotEmpty) {
        await DatabaseHelper.instance.insertHistory(
          HistoryItem(
            title: 'Pages extraites (${generatedPaths.length} images)',
            path: generatedPaths.first, // Ouvrir l'historique ouvrira la 1ère image
            operation: 'PDF → Image',
            date: DateTime.now(),
          ),
        );
      }
    } catch (e) {
      print("Erreur lors de la conversion PDF vers Image : $e");
    }
    
    return generatedPaths;
  }
}

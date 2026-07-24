import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';
import 'package:path/path.dart' as p;

class ImageService {
  /// Convertit une liste d'images en un seul fichier PDF.
  /// [imagePaths] est la liste des chemins locaux vers les images.
  /// [isA4] détermine si le format de page est A4 (true) ou Lettre US (false).
  Future<String?> convertImagesToPdf(List<String> imagePaths, {bool isA4 = true}) async {
    try {
      // 1. Initialisation d'un nouveau document PDF
      final pdf = pw.Document();
      
      // Définition du format de la page selon le choix de l'utilisateur
      final format = isA4 ? PdfPageFormat.a4 : PdfPageFormat.letter;

      // 2. Traitement de chaque image
      for (String path in imagePaths) {
        final File file = File(path);
        if (await file.length() > 32 * 1024 * 1024) {
          throw FileSystemException('Image trop volumineuse (limite : 32 Mo)', path);
        }
        final Uint8List bytes = await file.readAsBytes();
        
        // Chargement de l'image en mémoire pour le package PDF
        final image = pw.MemoryImage(bytes);
        
        // 3. Ajout d'une nouvelle page avec l'image centrée et ajustée
        pdf.addPage(
          pw.Page(
            pageFormat: format,
            // Suppression des marges pour maximiser l'espace si besoin, 
            // ou conservation des marges par défaut.
            margin: const pw.EdgeInsets.all(20),
            build: (pw.Context context) {
              return pw.Center(
                child: pw.Image(image, fit: pw.BoxFit.contain),
              );
            },
          ),
        );
      }

      // 4. Détermination du dossier de sauvegarde local
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'PhotoToPdf_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = p.join(appDocDir.path, fileName);
      
      // 5. Sauvegarde du fichier final sur l'appareil
      final File outFile = File(outputPath);
      await outFile.writeAsBytes(await pdf.save());
      
      // Sauvegarde automatique dans l'historique
      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputPath,
          operation: 'Images → PDF',
          date: DateTime.now(),
        ),
      );
      
      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la conversion des images en PDF : $e');
      return null;
    }
  }
}

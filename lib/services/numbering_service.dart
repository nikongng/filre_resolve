import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';

import '../database/db_helper.dart';
import '../models/history_item.dart';

class NumberingService {
  Future<String?> addPageNumbers(String inputPath) async {
    try {
      // Lire le PDF
      final File file = File(inputPath);
      final Uint8List bytes = await file.readAsBytes();
      final PdfDocument document = PdfDocument(inputBytes: bytes);

      // Style du texte
      final PdfFont font =
          PdfStandardFont(PdfFontFamily.helvetica, 10);

      final PdfBrush brush = PdfSolidBrush(PdfColor(0, 0, 0));

      // Champs automatiques
      final PdfPageNumberField pageNumberField =
          PdfPageNumberField(font: font, brush: brush);

      final PdfPageCountField pageCountField =
          PdfPageCountField(font: font, brush: brush);

      // Texte composite : "Page X de Y"
      final PdfCompositeField compositeField = PdfCompositeField(
        fields: <PdfAutomaticField>[
          pageNumberField,
          pageCountField,
        ],
        text: 'Page {0} de {1}',
      );

      // Appliquer sur chaque page
      for (int i = 0; i < document.pages.count; i++) {
        final PdfPage page = document.pages[i];

        compositeField.draw(
          page.graphics,
          Offset(
            (page.size.width / 2) - 20,
            page.size.height - 30,
          ),
        );
      }

      // Sauvegarde du fichier
      final Directory appDocDir =
          await getApplicationDocumentsDirectory();

      final String fileName =
          'Numbered_${DateTime.now().millisecondsSinceEpoch}.pdf';

      final String outputPath = '${appDocDir.path}/$fileName';

      final File outFile = File(outputPath);
      await outFile.writeAsBytes(await document.save());

      document.dispose();

      // Historique local
      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputPath,
          operation: 'Numérotation',
          date: DateTime.now(),
        ),
      );

      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la numérotation : $e');
      return null;
    }
  }
}
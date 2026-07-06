import 'dart:io';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';

class ScannerService {
  /// Transforme une image croppée en fichier PDF
  Future<String?> saveImageAsPdf(File imageFile) async {
    try {
      final pdf = pw.Document();
      final image = pw.MemoryImage(await imageFile.readAsBytes());

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain));
          },
        ),
      );

      final outputDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Scan_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final outputFile = File('${outputDir.path}/$fileName');
      
      await outputFile.writeAsBytes(await pdf.save());
      
      // Enregistrement automatique du nouveau scan
      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputFile.path,
          operation: 'Scanner',
          date: DateTime.now(),
        ),
      );
      
      return outputFile.path;
    } catch (e) {
      return null;
    }
  }
}
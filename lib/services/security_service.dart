import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';
import 'pdf_file_guard.dart';
import 'package:path/path.dart' as p;

class SecurityService {
  /// Applique un mot de passe et des restrictions à un PDF.
  Future<String?> protectPdf(
    String inputPath, {
    required String userPassword,
    bool allowPrinting = false,
    bool allowCopying = false,
  }) async {
    try {
      await PdfFileGuard.ensureReadable(inputPath);
      final File file = File(inputPath);
      final Uint8List bytes = await file.readAsBytes();
      
      final PdfDocument document = PdfDocument(inputBytes: bytes);

      // Configuration de la sécurité (AES 256 bits)
      document.security.algorithm = PdfEncryptionAlgorithm.aesx256Bit;
      document.security.userPassword = userPassword;

      // Gestion des permissions
      final PdfPermissions permissions = document.security.permissions;
      permissions.clear();
      if (allowPrinting) {
        permissions.add(PdfPermissionsFlags.print);
      }
      if (allowCopying) {
        permissions.add(PdfPermissionsFlags.copyContent);
      }

      // Sauvegarde
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Secured_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = p.join(appDocDir.path, fileName);
      
      final File outFile = File(outputPath);
      await outFile.writeAsBytes(await document.save());
      document.dispose();
      
      // Enregistrement en base de données SQLite hors ligne
      await DatabaseHelper.instance.insertHistory(
        HistoryItem(
          title: fileName,
          path: outputPath,
          operation: 'Protection',
          date: DateTime.now(),
        ),
      );
      
      return outputPath;
    } catch (e) {
      debugPrint('Erreur lors de la sécurisation : $e');
      return null;
    }
  }
}

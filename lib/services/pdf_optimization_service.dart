import 'package:image/image.dart' as img;
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:flutter/foundation.dart';
import 'dart:ui'; // Import requis pour définir la classe 'Rect'
/// Service pour gérer l'insertion optimisée dans un PDF Syncfusion.
class PdfOptimizationService {
  
  /// Ajoute une image au document PDF après l'avoir compressée.
  /// Idéal pour les documents scannés.
  static Future<void> addOptimizedScan(
    PdfDocument document, 
    Uint8List originalBytes
  ) async {
    final page = document.pages.add();
    
    // 1. Prétraitement de l'image (Compression & Optimisation)
    final compressedBytes = await _processScan(originalBytes);
    
    // 2. Création de l'image PDF à partir des octets optimisés
    final PdfBitmap image = PdfBitmap(compressedBytes);
    
    // 3. Dessiner l'image sur la page
    page.graphics.drawImage(
      image,
      Rect.fromLTWH(0, 0, page.size.width, page.size.height),
    );
  }

  /// Traitement lourd : redimensionnement, grayscale et encodage JPEG
  static Future<Uint8List> _processScan(Uint8List bytes) async {
    // Utilisation de l'isolat pour ne pas bloquer l'UI lors du traitement
    return await compute(_compressImage, bytes);
  }

  static Uint8List _compressImage(Uint8List bytes) {
    final img.Image? image = img.decodeImage(bytes);
    if (image == null) return bytes;

    // Redimensionnement : 1200px de large est suffisant pour une lecture claire
    final img.Image resized = img.copyResize(image, width: 1200);

    // Conversion en noir et blanc (Grayscale) pour réduire drastiquement le poids
    final img.Image gray = img.grayscale(resized);

    // Encodage JPEG qualité 65 : le meilleur ratio poids/lisibilité
    return Uint8List.fromList(img.encodeJpg(gray, quality: 65));
  }
}

// Fonction utilitaire pour éviter de bloquer l'interface

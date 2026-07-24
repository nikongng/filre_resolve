import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:pdfx/pdfx.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

/// Service permettant d'extraire le texte d'un fichier PDF
class OcrPdfService {
  final TextRecognizer _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

  Future<String> extractTextFromPdf(String pdfPath) async {
    final document = await PdfDocument.openFile(pdfPath);
    final directory = await getApplicationDocumentsDirectory();
    final StringBuffer extractedText = StringBuffer();

    try {
      for (int i = 1; i <= document.pagesCount; i++) {
        final page = await document.getPage(i);
        
        // CORRECTION : Utilisation de render avec format optionnel 
        // Si PdfPageFormat pose problème, render() par défaut produit une image
        final pageImage = await page.render(
          width: page.width,
          height: page.height,
        );

        if (pageImage != null) {
          final tempFile = File(p.join(directory.path, 'temp_page_$i.png'));
          await tempFile.writeAsBytes(pageImage.bytes);
          
          final inputImage = InputImage.fromFile(tempFile);
          final RecognizedText recognizedText = await _textRecognizer.processImage(inputImage);
          
          extractedText.writeln("--- Page $i ---");
          extractedText.writeln(recognizedText.text);
          extractedText.writeln();
          
          await tempFile.delete();
        }
        await page.close();
      }
    } catch (e) {
      return "Erreur lors de l'extraction : $e";
    } finally {
      await document.close();
    }
    
    return extractedText.toString();
  }

  void dispose() {
    _textRecognizer.close();
  }
}

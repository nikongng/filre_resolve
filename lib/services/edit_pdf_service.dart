import 'dart:io';
import 'dart:ui';

import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/pdf_edit_style.dart';


class EditPdfService {


  /// Remplacement d'un texte avec conservation du style
  Future<String?> replaceStyledTextInPdf({

    required String sourcePath,

    required PdfEditStyle style,

    required String newText,

    int pageIndex = 0,

  }) async {


    try {


      final File file =
          File(sourcePath);



      final List<int> bytes =
          await file.readAsBytes();



      final PdfDocument document =
          PdfDocument(
            inputBytes: bytes,
          );



      if(pageIndex >= document.pages.count){

        document.dispose();

        return null;

      }



      final PdfPage page =
          document.pages[pageIndex];



      // Effacer ancien texte

      page.graphics.drawRectangle(

        bounds: style.bounds,

        brush:
        PdfSolidBrush(

          PdfColor(
            255,
            255,
            255,
          ),

        ),

      );





      // Police compatible Syncfusion 30.x

      final PdfFont font =
          PdfStandardFont(

            PdfFontFamily.helvetica,

            style.fontSize,

          );





      // Couleur conservée

      final PdfColor textColor =
          PdfColor(

            style.color.red,

            style.color.green,

            style.color.blue,

          );





      // Dessiner le nouveau texte

      page.graphics.drawString(

        newText,

        font,

        bounds: style.bounds,

        brush:
        PdfSolidBrush(

          textColor,

        ),

      );





      return await _saveDocument(document);



    }

    catch (e, stackTrace) {
      print("===== ERREUR PDF =====");
      print(e);
      print(stackTrace);
      return null;
    }


  }








  /// Remplacement simple sans style

  Future<String?> replaceTextInPdf({

    required String sourcePath,

    required String newText,

    required Rect textBounds,

    int pageIndex = 0,

    double fontSize = 16,

  }) async {



    try {



      final File file =
          File(sourcePath);



      final bytes =
          await file.readAsBytes();




      final PdfDocument document =
          PdfDocument(

            inputBytes: bytes,

          );




      final PdfPage page =
          document.pages[pageIndex];





      // Cacher ancien texte

      page.graphics.drawRectangle(

        bounds:textBounds,

        brush:
        PdfSolidBrush(

          PdfColor(
            255,
            255,
            255,
          ),

        ),

      );





      // Nouveau texte

      page.graphics.drawString(

        newText,


        PdfStandardFont(

          PdfFontFamily.helvetica,

          fontSize,

        ),



        bounds:textBounds,



        brush:
        PdfSolidBrush(

          PdfColor(
            0,
            0,
            0,
          ),

        ),

      );





      return await _saveDocument(document);



    }

    catch (e, stackTrace) {
      print("===== ERREUR PDF =====");
      print(e);
      print(stackTrace);
      return null;
    }


  }









  /// Ajouter un nouveau texte

  Future<String?> addTextToPdf(

      String sourcePath,

      String text,

      Offset position, {

        Rect? clearBounds,

        int pageIndex = 0,

      }) async {



    try {



      final File file =
          File(sourcePath);




      final bytes =
          await file.readAsBytes();




      final PdfDocument document =
          PdfDocument(

            inputBytes: bytes,

          );




      final PdfPage page =
          document.pages[pageIndex];





      if(clearBounds != null){


        page.graphics.drawRectangle(

          bounds: clearBounds,


          brush:
          PdfSolidBrush(

            PdfColor(
              255,
              255,
              255,
            ),

          ),

        );


      }






      page.graphics.drawString(

        text,


        PdfStandardFont(

          PdfFontFamily.helvetica,

          16,

        ),




        bounds:
        Rect.fromLTWH(

          position.dx,

          position.dy,

          300,

          40,

        ),




        brush:
        PdfSolidBrush(

          PdfColor(
            0,
            0,
            0,
          ),

        ),


      );






      return await _saveDocument(document);



    }

    catch (e, stackTrace) {
      print("===== ERREUR PDF =====");
      print(e);
      print(stackTrace);
      return null;
    }



  }









  /// Sauvegarde commune

  Future<String?> _saveDocument(

      PdfDocument document

      ) async {


    try {


      final Directory dir =
          await getApplicationDocumentsDirectory();




      final String outputPath =

          '${dir.path}/edited_${DateTime.now().millisecondsSinceEpoch}.pdf';




      final File output =
          File(outputPath);





      await output.writeAsBytes(

        await document.save(),

      );




      document.dispose();




      return outputPath;



    }

    catch (e, stackTrace) {
  print("===== ERREUR PDF =====");
  print(e);
  print(stackTrace);
  document.dispose();
  return null;
}

  }


}
import 'dart:io';
import 'dart:ui';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/pdf_difference.dart';



class PdfAnnotationService {



  Future<String> annotatePdf({

    required String inputPath,

    required List<PdfDifference> differences,

    required String outputPath,

  }) async {



    final bytes =
    await File(inputPath).readAsBytes();





    final document =
    PdfDocument(

      inputBytes: bytes,

    );






    for(final difference in differences) {



      // Ignorer les éléments sans position

      if(!difference.hasPosition) {

        continue;

      }






      final pageIndex =
          difference.page - 1;





      if(pageIndex < 0 ||
          pageIndex >= document.pages.count) {

        continue;

      }





      final page =
      document.pages[pageIndex];






      final Rect bounds =
      Rect.fromLTWH(

        difference.x!,

        difference.y!,

        difference.width!,

        difference.height!,

      );







      PdfColor annotationColor;






      if(difference.type ==
          DifferenceType.removed) {



        annotationColor =
        PdfColor(

          255,

          0,

          0,

        );



      }

      else if(difference.type ==
          DifferenceType.added) {



        annotationColor =
        PdfColor(

          0,

          180,

          0,

        );



      }

      else {



        continue;

      }








      final annotation =
      PdfTextMarkupAnnotation(

        bounds,

        difference.text,

        annotationColor,

      );







      annotation.textMarkupAnnotationType =

      difference.type ==
          DifferenceType.removed

          ?

      PdfTextMarkupAnnotationType.underline

          :

      PdfTextMarkupAnnotationType.highlight;








      page.annotations.add(

        annotation,

      );




    }







    final List<int> savedBytes =
    await document.save();





    document.dispose();







    final file =
    File(outputPath);






    await file.writeAsBytes(

      savedBytes,

      flush:true,

    );







    return outputPath;



  }



}
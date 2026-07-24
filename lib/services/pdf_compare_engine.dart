import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/pdf_difference.dart';
import '../models/page_difference.dart';

import 'pdf_compare_service.dart';
import 'pdf_position_service.dart';
import 'pdf_annotation_service.dart';



class PdfCompareProgress {


  final String message;


  final double progress;


  final int? currentPage;


  final int? totalPages;


  final int differenceCount;



  PdfCompareProgress({

    required this.message,

    required this.progress,

    this.currentPage,

    this.totalPages,

    this.differenceCount = 0,

  });


}







class PdfCompareResult {


  final String pdfA;


  final String pdfB;


  final List<PageDifference> differences;


  final int differenceCount;



  PdfCompareResult({

    required this.pdfA,

    required this.pdfB,

    required this.differences,

    required this.differenceCount,

  });


}










class PdfCompareEngine {



  final PdfCompareService _compareService;


  final PdfPositionService _positionService;


  final PdfAnnotationService _annotationService;





  PdfCompareEngine({

    PdfCompareService? compareService,

    PdfPositionService? positionService,

    PdfAnnotationService? annotationService,

  })


      :

        _compareService =
        compareService ?? PdfCompareService(),



        _positionService =
        positionService ?? PdfPositionService(),



        _annotationService =
        annotationService ?? PdfAnnotationService();









  Future<PdfCompareResult> compare({

    required String oldPdfPath,

    required String newPdfPath,


    Function(PdfCompareProgress progress)?
    onProgress,


  }) async {



    void progress(

        String message,

        double value, {

          int? page,

          int? total,

          int count = 0,

        }){


      debugPrint(
          "$message ${(value * 100).toInt()}%"
      );



      onProgress?.call(

        PdfCompareProgress(

          message: message,

          progress: value,

          currentPage: page,

          totalPages: total,

          differenceCount: count,

        ),

      );


    }









    progress(

      "Chargement du document ancien...",

      0.05,

    );





    final oldFile =
    File(oldPdfPath);



    final newFile =
    File(newPdfPath);





    if(!await oldFile.exists() ||
        !await newFile.exists()){


      throw Exception(
          "Fichier PDF introuvable"
      );


    }









    final bytesA =
    await oldFile.readAsBytes();




    progress(

      "Chargement du document nouveau...",

      0.10,

    );





    final bytesB =
    await newFile.readAsBytes();









    progress(

      "Ouverture des documents PDF...",

      0.15,

    );





    final documentA =
    PdfDocument(

      inputBytes: bytesA,

    );





    final documentB =
    PdfDocument(

      inputBytes: bytesB,

    );





    final extractorA =
    PdfTextExtractor(documentA);



    final extractorB =
    PdfTextExtractor(documentB);







    final totalPages =

    documentA.pages.count >
        documentB.pages.count

        ?

    documentA.pages.count

        :

    documentB.pages.count;






    progress(

      "Analyse des pages PDF...",

      0.20,

      total: totalPages,

    );








    final List<PageDifference> pageDifferences =
    [];



    List<PdfDifference> removed =
    [];



    List<PdfDifference> added =
    [];









    for(int page = 0;
    page < totalPages;
    page++){



      final current =
          page + 1;





      progress(

        "Comparaison page $current/$totalPages",

        0.20 +
            ((current / totalPages) * 0.45),


        page: current,

        total: totalPages,


        count:
        pageDifferences.length,

      );








      final textA =

      page < documentA.pages.count

          ?

      extractorA.extractText(

        startPageIndex: page,

        endPageIndex: page,

      )

          :

      "";







      final textB =

      page < documentB.pages.count

          ?

      extractorB.extractText(

        startPageIndex: page,

        endPageIndex: page,

      )

          :

      "";








      final result =

      _compareService.comparePageText(

        page: current,

        oldText: textA,

        newText: textB,

      );







      final changes =

      result.where(

            (item)=>

        item.type !=
            DifferenceType.unchanged,

      ).toList();








      if(changes.isNotEmpty){



        pageDifferences.add(

          PageDifference(

            page: current,

            differences: changes,

          ),

        );





        removed.addAll(

          changes.where(

                (d)=>

            d.type ==
                DifferenceType.removed,

          ),

        );





        added.addAll(

          changes.where(

                (d)=>

            d.type ==
                DifferenceType.added,

          ),

        );


      }



    }








    documentA.dispose();

    documentB.dispose();








    progress(

      "Recherche des positions dans le document ancien...",

      0.70,

      count: removed.length,

    );






    removed =

    await _positionService.attachPositions(

      pdfPath: oldPdfPath,

      differences: removed,

    );








    progress(

      "Recherche des positions dans le document nouveau...",

      0.78,

      count: added.length,

    );






    added =

    await _positionService.attachPositions(

      pdfPath: newPdfPath,

      differences: added,

    );








    progress(

      "Préparation des annotations PDF...",

      0.85,

    );






    final directory =
    await getTemporaryDirectory();







    final annotatedA =

    await _annotationService.annotatePdf(

      inputPath: oldPdfPath,

      differences: removed,

      outputPath:

      p.join(directory.path, 'compare_old.pdf'),

    );

    progress(

      "Annotation du nouveau document...",

      0.92,

    );
    final annotatedB =
    await _annotationService.annotatePdf(

      inputPath: newPdfPath,

      differences: added,

      outputPath:

      p.join(directory.path, 'compare_new.pdf'),

    );

    progress(

      "Comparaison terminée",

      1.0,

      count: pageDifferences.length,
    );

    return PdfCompareResult(

      pdfA: annotatedA,

      pdfB: annotatedB,

      differences: pageDifferences,
      differenceCount:
      pageDifferences.length,
    );
  }
}

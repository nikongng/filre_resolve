import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/pdf_difference.dart';



class PdfPositionService {



  Future<List<PdfDifference>> attachPositions({

    required String pdfPath,

    required List<PdfDifference> differences,

  }) async {



    if(differences.isEmpty){

      return [];

    }





    final bytes =
    await File(pdfPath).readAsBytes();





    final document =
    PdfDocument(

      inputBytes: bytes,

    );





    final extractor =
    PdfTextExtractor(document);





    // Cache des lignes par page

    final Map<int, List<TextLine>> pageLines = {};





    for(int page = 0;
    page < document.pages.count;
    page++){



      pageLines[page] =
      extractor.extractTextLines(

        startPageIndex: page,

        endPageIndex: page,

      ).toList();



    }







    final updated =
    <PdfDifference>[];



    for(final difference in differences){



      if(difference.type ==
          DifferenceType.unchanged){


        updated.add(difference);

        continue;


      }






      final pageIndex =
          difference.page - 1;





      final lines =
          pageLines[pageIndex] ?? [];






      TextLine? foundLine;





      for(final line in lines){



        if(_containsWord(

          line.text,

          difference.text,

        )){


          foundLine = line;

          break;


        }


      }








      if(foundLine != null){



        updated.add(

          PdfDifference(

            page:
            difference.page,


            type:
            difference.type,


            text:
            difference.text,



            x:
            foundLine.bounds.left,



            y:
            foundLine.bounds.top,



            width:
            foundLine.bounds.width,



            height:
            foundLine.bounds.height,


          ),

        );



      }

      else{


        updated.add(difference);


      }





    }







    document.dispose();



    return updated;



  }









  bool _containsWord(

      String line,

      String word,

      ){



    if(word.trim().isEmpty){

      return false;

    }





    final cleanLine =
    line

        .toLowerCase()

        .replaceAll(
        RegExp(r'[^\w\s]'),
        ''
    );





    final cleanWord =
    word

        .toLowerCase()

        .replaceAll(
        RegExp(r'[^\w\s]'),
        ''
    );





    return cleanLine.contains(cleanWord);



  }



}
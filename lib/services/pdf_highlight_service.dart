import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';





class PdfHighlightService {





  Future<String> highlightText({


    required String pdfPath,


    required String text,


    required String outputPath,


  }) async {





    final bytes =

    await File(pdfPath).readAsBytes();






    final document =

    PdfDocument(

      inputBytes: bytes,

    );






    final extractor =

    PdfTextExtractor(document);







    final searchText =

    _cleanText(text);









    for(int pageIndex = 0;

    pageIndex < document.pages.count;

    pageIndex++){





      final lines =

      extractor.extractTextLines(



        startPageIndex:

        pageIndex,



        endPageIndex:

        pageIndex,



      );







      for(final line in lines){





        final currentText =

        _cleanText(

          line.text,

        );








        if(_containsMatch(

          currentText,

          searchText,

        )){





          final annotation =

          PdfTextMarkupAnnotation(



            line.bounds,



            'Similarité détectée',



            PdfColor(

              255,

              255,

              0,

            ),



          );







          document

              .pages[pageIndex]

              .annotations

              .add(annotation);







        }





      }





    }









    final outputBytes =

    await document.save();







    document.dispose();









    await File(outputPath)

        .writeAsBytes(outputBytes);







    return outputPath;



  }












  bool _containsMatch(


      String source,


      String target,


      ){





    if(source.isEmpty ||

        target.isEmpty){


      return false;


    }






    if(source.contains(target)){


      return true;


    }









    final targetWords =

    target

        .split(' ')

        .where(

            (word) =>

        word.length > 3

    )

        .toList();






    if(targetWords.isEmpty){


      return false;


    }









    int found = 0;






    for(final word in targetWords){



      if(source.contains(word)){



        found++;



      }



    }









    return found >=

        (targetWords.length / 2).ceil();





  }












  String _cleanText(

      String value

      ){





    return value

        .toLowerCase()

        .replaceAll(

      RegExp(

        r'[^a-z0-9àâçéèêëîïôöùûü\s]',

      ),

      '',

    )

        .replaceAll(

      RegExp(

        r'\s+',

      ),

      ' ',

    )

        .trim();





  }





}
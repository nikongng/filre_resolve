import 'dart:io';
import 'dart:ui';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/similarity_match.dart';



class PdfSimilarityPositionService {



  Future<SimilarityMatch> attachPosition({

    required SimilarityMatch match,

    required String pdfA,

    required String pdfB,

  }) async {



    Rect? boundsA;

    Rect? boundsB;



    if(match.pageA != null){


      boundsA = await _findTextPosition(

        pdfPath: pdfA,

        page: match.pageA!,

        text: match.textA,

      );


    }






    if(match.pageB != null){


      boundsB = await _findTextPosition(

        pdfPath: pdfB,

        page: match.pageB!,

        text: match.textB,

      );


    }








    return SimilarityMatch(

      textA: match.textA,

      textB: match.textB,

      similarity: match.similarity,

      confidence: match.confidence,

      pageA: match.pageA,

      pageB: match.pageB,

      boundsA: boundsA,

      boundsB: boundsB,

    );



  }

  Future<List<SimilarityMatch>> attachPositions({
    required List<SimilarityMatch> matches,
    required String pdfA,
    required String pdfB,
  }) async {
    if (matches.isEmpty) return <SimilarityMatch>[];

    final sourceDocument = PdfDocument(
      inputBytes: await File(pdfA).readAsBytes(),
    );
    final targetDocument = PdfDocument(
      inputBytes: await File(pdfB).readAsBytes(),
    );
    final sourceExtractor = PdfTextExtractor(sourceDocument);
    final targetExtractor = PdfTextExtractor(targetDocument);
    final sourceLines = <int, List<dynamic>>{};
    final targetLines = <int, List<dynamic>>{};

    List<dynamic> linesFor(
      PdfTextExtractor extractor,
      PdfDocument document,
      Map<int, List<dynamic>> cache,
      int page,
    ) {
      if (page <= 0 || page > document.pages.count) {
        return const <dynamic>[];
      }
      return cache.putIfAbsent(
        page,
        () => List<dynamic>.from(extractor.extractTextLines(
          startPageIndex: page - 1,
          endPageIndex: page - 1,
        )),
      );
    }

    Rect? findPosition(List<dynamic> lines, String text) {
      for (final line in lines) {
        if (_containsText(line.text, text)) {
          return Rect.fromLTWH(
            line.bounds.left,
            line.bounds.top,
            line.bounds.width,
            line.bounds.height,
          );
        }
      }
      return null;
    }

    try {
      return matches.map((match) {
        final boundsA = match.pageA == null
            ? null
            : findPosition(
                linesFor(sourceExtractor, sourceDocument, sourceLines, match.pageA!),
                match.textA,
              );
        final boundsB = match.pageB == null
            ? null
            : findPosition(
                linesFor(targetExtractor, targetDocument, targetLines, match.pageB!),
                match.textB,
              );
        return match.copyWith(boundsA: boundsA, boundsB: boundsB);
      }).toList();
    } finally {
      sourceDocument.dispose();
      targetDocument.dispose();
    }
  }









  Future<Rect?> _findTextPosition({

    required String pdfPath,

    required int page,

    required String text,

  }) async {



    try {



      final bytes =

      await File(pdfPath)

          .readAsBytes();





      final document =

      PdfDocument(

        inputBytes: bytes,

      );





      if(page <= 0 ||

          page > document.pages.count){


        document.dispose();

        return null;


      }







      final extractor =

      PdfTextExtractor(

          document

      );








      final lines =

      extractor.extractTextLines(

        startPageIndex:

        page - 1,


        endPageIndex:

        page - 1,

      );








      for(final line in lines){



        if(_containsText(

          line.text,

          text,

        )){



          final rect = Rect.fromLTWH(

            line.bounds.left,

            line.bounds.top,

            line.bounds.width,

            line.bounds.height,

          );





          document.dispose();


          return rect;


        }


      }






      document.dispose();



    }

    catch(e){


      return null;


    }




    return null;


  }









  bool _containsText(

      String source,

      String target,

      ){



    final a =

    _clean(source);



    final b =

    _clean(target);





    if(b.isEmpty){

      return false;

    }






    return a.contains(b)

        ||

        b.contains(a);



  }









  String _clean(String value){



    return value

        .toLowerCase()

        .replaceAll(

        RegExp(

            r'[^\w\s]'

        ),

        ''

    )

        .replaceAll(

        RegExp(

            r'\s+'

        ),

        ' '

    )

        .trim();


  }



}

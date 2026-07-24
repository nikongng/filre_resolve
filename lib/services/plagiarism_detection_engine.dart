import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/similarity_match.dart';
import '../models/plagiarism_result.dart';
import '../models/page_plagiarism_score.dart';
import '../models/plagiarism_level.dart';

import 'pdf_similarity_position_service.dart';
import 'pdf_file_guard.dart';



class PlagiarismProgress {


  final String message;


  final double progress;


  final int matches;



  PlagiarismProgress({

    required this.message,

    required this.progress,

    this.matches = 0,

  });


}




class _PdfSentence {


  final String text;


  final int page;


  final Set<String> words;



  _PdfSentence({

    required this.text,

    required this.page,

    required this.words,

  });


}









class PlagiarismDetectionEngine {



  final PdfSimilarityPositionService
  _positionService =
  PdfSimilarityPositionService();








  Future<PlagiarismResult> analyze({

    required String sourcePdf,

    required String targetPdf,

    Function(PlagiarismProgress)?
    onProgress,


  }) async {

    await PdfFileGuard.ensureReadable(sourcePdf);
    await PdfFileGuard.ensureReadable(targetPdf);



    void update(

        String message,

        double value,

        int matches,

        ){

      debugPrint(
          "$message ${(value*100).toInt()}%"
      );


      onProgress?.call(

        PlagiarismProgress(

          message: message,

          progress: value,

          matches: matches,

        ),

      );


    }






    update(

      "Chargement du document source",

      0.05,

      0,

    );





    final sourceBytes =

    await File(sourcePdf)
        .readAsBytes();






    update(

      "Chargement du document analysé",

      0.10,

      0,

    );





    final targetBytes =

    await File(targetPdf)
        .readAsBytes();








    final sourceDocument =

    PdfDocument(

      inputBytes: sourceBytes,

    );





    final targetDocument =

    PdfDocument(

      inputBytes: targetBytes,

    );








    final sourceExtractor =

    PdfTextExtractor(
        sourceDocument
    );




    final targetExtractor =

    PdfTextExtractor(
        targetDocument
    );








    update(

      "Extraction des phrases",

      0.20,

      0,

    );







    final sourceSentences =

    _extractSentences(

      sourceExtractor,

      sourceDocument.pages.count,

    );







    final targetSentences =

    _extractSentences(

      targetExtractor,

      targetDocument.pages.count,

    );







    update(

      "Création des signatures locales",

      0.30,

      0,

    );





    final targetIndex =

    _createIndex(
        targetSentences
    );








    update(

      "Recherche des correspondances",

      0.35,

      0,

    );





    final List<SimilarityMatch> matches=[];


    final Map<int,List<double>>
    pageScores={};

    for (int page = 1; page <= sourceDocument.pages.count; page++) {
      pageScores[page] = <double>[];
    }





    int processed = 0;





    for(final source in sourceSentences){



      final candidates =

      _findCandidates(

        source,

        targetIndex,

      );



      double bestScore = 0;


      _PdfSentence?
      bestSentence;





      for(final target in candidates){


        final score =

        _similarity(

          source.words,

          target.words,

        );



        if(score > bestScore){


          bestScore = score;


          bestSentence = target;


        }



      }



      pageScores
          .putIfAbsent(source.page, () => <double>[])
          .add(bestScore);

      if(bestSentence != null &&
          bestScore >= 0.45){



        matches.add(

          SimilarityMatch(

            pageA:
            source.page,


            pageB:
            bestSentence.page,


            textA:
            source.text,


            textB:
            bestSentence.text,


            similarity:
            bestScore,

          ),

        );





      }




      processed++;



      if(processed % 10 ==0){


        update(

          "Recherche des correspondances",

          0.35 +
              (processed /
                  sourceSentences.length)
                  *
                  0.35,

          matches.length,

        );


      }



    }
        update(

      "Recherche des positions dans les PDF",

      0.75,

      matches.length,

    );





    final positionedMatches = await _positionService.attachPositions(
      matches: matches,
      pdfA: sourcePdf,
      pdfB: targetPdf,
    );






    for(final match in const <SimilarityMatch>[]){



      final positioned =

      await _positionService.attachPosition(

        match: match,

        pdfA: sourcePdf,

        pdfB: targetPdf,

      );



      positionedMatches.add(
          positioned
      );


    }







    update(

      "Calcul des scores par page",

      0.85,

      positionedMatches.length,

    );







    final List<PagePlagiarismScore>
    pageResults = [];






    pageScores.forEach(

            (page, values){



          





          final score = values.isEmpty
              ? 0.0
              : values.reduce((a, b) => a + b) / values.length;








          pageResults.add(

            PagePlagiarismScore(

              page: page,

              score: score,

              matchesCount: values.where((value) => value >= 0.45).length,

            ),

          );



        }

    );









    final allSentenceScores = pageScores.values
        .expand((scores) => scores)
        .toList();
    double globalScore = allSentenceScores.isEmpty
        ? 0.0
        : allSentenceScores.reduce((a, b) => a + b) /
            allSentenceScores.length;













    update(

      "Evaluation du niveau de similarité",

      0.92,

      positionedMatches.length,

    );








    final level =

    _calculateLevel(

      globalScore,

    );









    sourceDocument.dispose();


    targetDocument.dispose();








    update(

      "Analyse terminée",

      1.0,

      positionedMatches.length,

    );









    return PlagiarismResult(


      globalScore:

      globalScore,



      matches:

      positionedMatches,



      pageScores:

      pageResults,



      level:

      level,


    );



  }













  PlagiarismLevel _calculateLevel(

      double score,

      ){



    final percent =

        score * 100;





    if(percent >= 80){



      return PlagiarismLevel.high;


    }





    if(percent >= 50){



      return PlagiarismLevel.medium;


    }






    if(percent >= 20){



      return PlagiarismLevel.low;


    }







    return PlagiarismLevel.none;


  }
    List<_PdfSentence> _extractSentences(

      PdfTextExtractor extractor,

      int pages,

      ){

    final List<_PdfSentence> result = [];



    for(int page = 0; page < pages; page++){



      final text = extractor.extractText(

        startPageIndex: page,

        endPageIndex: page,

      );



      final sentences = text

          .split(

          RegExp(r'[.!?\n]')

      )

          .map(

              (e)=>e.trim()

      )

          .where(

              (e)=>e.length > 30

      );







      for(final sentence in sentences){



        final words = _clean(sentence);



        if(words.length < 5){

          continue;

        }




        result.add(

          _PdfSentence(

            text: sentence,

            page: page + 1,

            words: words,

          ),

        );



      }



    }



    return result;


  }









  Map<String,List<_PdfSentence>> _createIndex(

      List<_PdfSentence> sentences,

      ){



    final Map<String,List<_PdfSentence>> index = {};




    for(final sentence in sentences){



      for(final word in sentence.words){



        index

            .putIfAbsent(

            word,

                ()=>[]

        )

            .add(sentence);



      }



    }



    return index;


  }









  List<_PdfSentence> _findCandidates(

      _PdfSentence source,

      Map<String,List<_PdfSentence>> index,

      ){



    final Map<String,_PdfSentence> unique = {};




    for(final word in source.words){



      final results = index[word];



      if(results == null){

        continue;

      }



      for(final sentence in results){



        unique.putIfAbsent(

            sentence.text,

                ()=>sentence

        );


      }



    }




    return unique.values.toList();


  }









  double _similarity(

      Set<String> first,

      Set<String> second,

      ){



    if(first.isEmpty || second.isEmpty){

      return 0;

    }





    final intersection =

    first

        .intersection(second)

        .length;






    final union =

    first

        .union(second)

        .length;






    if(union == 0){

      return 0;

    }






    return intersection / union;


  }









  Set<String> _clean(

      String text,

      ){
    return text
        .toLowerCase()
        .replaceAll(
        RegExp(r'[^\w\s]'),
       ''
    )
        .split(
        RegExp(r'\s+')
    )
        .where(
            (word)=>
        word.length > 3
    )
        .toSet();
  }
}

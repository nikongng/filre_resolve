import '../models/pdf_difference.dart';


class PdfCompareService {


  /// Compare deux textes et retourne
  /// la liste des différences mot par mot
  List<PdfDifference> comparePageText(
      {
        required int page,
        required String oldText,
        required String newText,
      }
      ) {


    final oldWords =
    _normalizeText(oldText);


    final newWords =
    _normalizeText(newText);



    final lcs =
    _buildLcsMatrix(
      oldWords,
      newWords,
    );



    return _extractDifferences(
      page,
      oldWords,
      newWords,
      lcs,
    );


  }






  // Nettoyage du texte PDF
  List<String> _normalizeText(
      String text,
      ) {


    return text
        .replaceAll('\n', ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim()
        .split(' ')
        .where(
          (word) => word.isNotEmpty,
    )
        .toList();


  }









  // Construction matrice LCS
  List<List<int>> _buildLcsMatrix(
      List<String> a,
      List<String> b,
      ) {



    final matrix =
    List.generate(
      a.length + 1,
          (_) =>
          List.filled(
            b.length + 1,
            0,
          ),
    );



    for(int i=1;
    i<=a.length;
    i++){


      for(int j=1;
      j<=b.length;
      j++){



        if(a[i-1] == b[j-1]){


          matrix[i][j] =
              matrix[i-1][j-1] + 1;



        }

        else{


          matrix[i][j] =
          matrix[i-1][j] >
              matrix[i][j-1]

              ?

          matrix[i-1][j]

              :

          matrix[i][j-1];


        }


      }


    }



    return matrix;

  }









  // Reconstruction des différences
  List<PdfDifference> _extractDifferences(
      int page,
      List<String> oldWords,
      List<String> newWords,
      List<List<int>> matrix,
      ) {



    final result =
    <PdfDifference>[];



    int i = oldWords.length;

    int j = newWords.length;



    while(i>0 && j>0){



      if(oldWords[i-1] ==
          newWords[j-1]){


        result.insert(

          0,

          PdfDifference(

            page:page,

            text:
            oldWords[i-1],

            type:
            DifferenceType.unchanged,

          ),

        );


        i--;
        j--;


      }



      else if(
      matrix[i-1][j]
          >=
          matrix[i][j-1]
      ){



        result.insert(

          0,

          PdfDifference(

            page:page,

            text:
            oldWords[i-1],

            type:
            DifferenceType.removed,

          ),

        );


        i--;


      }



      else {



        result.insert(

          0,

          PdfDifference(

            page:page,

            text:
            newWords[j-1],

            type:
            DifferenceType.added,

          ),

        );


        j--;


      }



    }






    while(i>0){


      result.insert(

        0,

        PdfDifference(

          page:page,

          text:
          oldWords[i-1],

          type:
          DifferenceType.removed,

        ),

      );


      i--;


    }





    while(j>0){


      result.insert(

        0,

        PdfDifference(

          page:page,

          text:
          newWords[j-1],

          type:
          DifferenceType.added,

        ),

      );


      j--;


    }



    return result;


  }



}
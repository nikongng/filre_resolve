import '../models/pdf_difference.dart';



class LcsCompare {



  List<PdfDifference> compare(

      String oldText,

      String newText,

      {

      required int page,

      }

      ) {



    final a =
    oldText.trim().isEmpty

        ?

    <String>[]

        :

    oldText.trim().split(
        RegExp(r'\s+')
    );





    final b =
    newText.trim().isEmpty

        ?

    <String>[]

        :

    newText.trim().split(
        RegExp(r'\s+')
    );





    final rows = a.length;

    final cols = b.length;





    final dp = List.generate(

      rows + 1,

          (_) => List.filled(
          cols + 1,
          0
      ),

    );







    // Construction matrice LCS

    for(int i = 1;
    i <= rows;
    i++){



      for(int j = 1;
      j <= cols;
      j++){



        if(a[i-1] == b[j-1]){


          dp[i][j] =
              dp[i-1][j-1] + 1;



        }

        else {



          dp[i][j] =

          dp[i-1][j] >
              dp[i][j-1]

              ?

          dp[i-1][j]

              :

          dp[i][j-1];



        }


      }


    }






    final List<PdfDifference> result = [];





    int i = rows;

    int j = cols;






    while(i > 0 && j > 0){



      if(a[i-1] == b[j-1]){


        result.insert(

          0,

          PdfDifference(

            page: page,

            type:
            DifferenceType.unchanged,

            text:
            a[i-1],

          ),

        );



        i--;

        j--;



      }



      else if(dp[i-1][j] >= dp[i][j-1]){



        result.insert(

          0,

          PdfDifference(

            page: page,

            type:
            DifferenceType.removed,

            text:
            a[i-1],

          ),

        );



        i--;



      }



      else {



        result.insert(

          0,

          PdfDifference(

            page: page,

            type:
            DifferenceType.added,

            text:
            b[j-1],

          ),

        );



        j--;



      }



    }







    while(i > 0){



      result.insert(

        0,

        PdfDifference(

          page: page,

          type:
          DifferenceType.removed,

          text:
          a[i-1],

        ),

      );



      i--;



    }







    while(j > 0){



      result.insert(

        0,

        PdfDifference(

          page: page,

          type:
          DifferenceType.added,

          text:
          b[j-1],

        ),

      );



      j--;



    }






    return result;


  }



}
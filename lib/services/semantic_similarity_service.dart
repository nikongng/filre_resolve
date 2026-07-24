import 'dart:math';



class SemanticSimilarityService {



  double compare(

      String textA,

      String textB,

      ){



    final jaccard =

    _jaccardSimilarity(

      textA,

      textB,

    );




    final cosine =

    _cosineSimilarity(

      textA,

      textB,

    );





    final semantic =

    _semanticApproximation(

      textA,

      textB,

    );






    return

        (jaccard * 0.4)

            +

        (cosine * 0.3)

            +

        (semantic * 0.3);



  }









  double _jaccardSimilarity(

      String a,

      String b,

      ){



    final wordsA = _words(a);

    final wordsB = _words(b);



    final intersection =

    wordsA.intersection(wordsB)
        .length;



    final union =

    wordsA.union(wordsB)
        .length;




    if(union == 0){

      return 0;

    }



    return intersection / union;


  }









  double _cosineSimilarity(

      String a,

      String b,

      ){



    final vectorA =

    _frequency(a);



    final vectorB =

    _frequency(b);




    final allWords =

    {

      ...vectorA.keys,

      ...vectorB.keys

    };




    double dot = 0;

    double normA = 0;

    double normB = 0;





    for(final word in allWords){


      final x =
      vectorA[word] ?? 0;



      final y =
      vectorB[word] ?? 0;



      dot += x*y;


      normA += x*x;


      normB += y*y;


    }







    if(normA == 0 || normB == 0){

      return 0;

    }





    return dot /

        (sqrt(normA) *

            sqrt(normB));



  }









  double _semanticApproximation(

      String a,

      String b,

      ){


    /*
       Future :
       Gemini embeddings
       OpenAI embeddings
       modèle local
    */



    final aWords =
    _words(a);



    final bWords =
    _words(b);




    int similar = 0;



    for(final word in aWords){


      for(final other in bWords){


        if(_sameRoot(word,other)){


          similar++;


          break;

        }


      }


    }






    if(aWords.isEmpty){

      return 0;

    }



    return similar /
        aWords.length;



  }









  bool _sameRoot(

      String a,

      String b,

      ){


    if(a == b){

      return true;

    }



    if(a.length < 5 ||
        b.length < 5){

      return false;

    }



    return

        a.substring(0,4)

            ==

        b.substring(0,4);



  }









  Set<String> _words(String text){


    return text

        .toLowerCase()

        .replaceAll(

        RegExp(
            r'[^\w\s]'
        ),

        ''

    )

        .split(

        RegExp(
            r'\s+'
        )

    )

        .where(
            (e)=>e.length>3
    )

        .toSet();



  }









  Map<String,double> _frequency(

      String text

      ){


    final result =
    <String,double>{};



    for(final word in _words(text)){


      result[word] =

          (result[word] ?? 0)+1;



    }



    return result;


  }


}
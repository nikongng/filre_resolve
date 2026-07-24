enum PlagiarismLevel {


  none,


  low,


  medium,


  high,


  critical,

}



extension PlagiarismLevelExtension on PlagiarismLevel {


  String get label {


    switch(this){


      case PlagiarismLevel.none:

        return "Aucune similarité";


      case PlagiarismLevel.low:

        return "Faible similarité";


      case PlagiarismLevel.medium:

        return "Similarité suspecte";


      case PlagiarismLevel.high:

        return "Risque élevé";


      case PlagiarismLevel.critical:

        return "Copie probable";


    }


  }



  static PlagiarismLevel fromScore(
      double score
      ){


    if(score < 0.20){

      return PlagiarismLevel.none;

    }


    if(score < 0.40){

      return PlagiarismLevel.low;

    }


    if(score < 0.70){

      return PlagiarismLevel.medium;

    }


    if(score < 0.90){

      return PlagiarismLevel.high;

    }


    return PlagiarismLevel.critical;


  }


}
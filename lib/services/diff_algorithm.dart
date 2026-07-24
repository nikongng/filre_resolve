enum DiffOperation {
  equal,
  insert,
  delete,
}


class DiffItem {

  final DiffOperation operation;

  final String value;


  DiffItem({
    required this.operation,
    required this.value,
  });

}



class MyersDiff {


  List<DiffItem> compare(
      List<String> oldWords,
      List<String> newWords,
      ) {

    final n = oldWords.length;
    final m = newWords.length;


    final matrix = List.generate(
      n + 1,
          (_) => List<int>.filled(m + 1, 0),
    );


    // Construction LCS interne
    for (int i = 1; i <= n; i++) {

      for (int j = 1; j <= m; j++) {


        if (oldWords[i - 1] == newWords[j - 1]) {

          matrix[i][j] =
              matrix[i - 1][j - 1] + 1;

        }

        else {

          matrix[i][j] =
          matrix[i - 1][j] >
              matrix[i][j - 1]
              ? matrix[i - 1][j]
              : matrix[i][j - 1];

        }

      }

    }



    // Reconstruction du résultat

    List<DiffItem> result = [];

    int i = n;
    int j = m;



    while (i > 0 && j > 0) {


      if (oldWords[i - 1] == newWords[j - 1]) {


        result.insert(
          0,
          DiffItem(
            operation: DiffOperation.equal,
            value: oldWords[i - 1],
          ),
        );


        i--;
        j--;


      }


      else if (matrix[i - 1][j] >= matrix[i][j - 1]) {


        result.insert(
          0,
          DiffItem(
            operation: DiffOperation.delete,
            value: oldWords[i - 1],
          ),
        );


        i--;


      }


      else {


        result.insert(
          0,
          DiffItem(
            operation: DiffOperation.insert,
            value: newWords[j - 1],
          ),
        );


        j--;


      }


    }



    while(i > 0){

      result.insert(
        0,
        DiffItem(
          operation: DiffOperation.delete,
          value: oldWords[i-1],
        ),
      );

      i--;

    }



    while(j > 0){

      result.insert(
        0,
        DiffItem(
          operation: DiffOperation.insert,
          value: newWords[j-1],
        ),
      );

      j--;

    }



    return result;

  }

}
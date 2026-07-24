import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';



class PdfTextPositionService {



  Future<List<dynamic>> findTextPosition(

      String path,

      String searchText,

      ) async {



    final bytes =
    await File(path).readAsBytes();




    final document =
    PdfDocument(

      inputBytes: bytes,

    );




    final extractor =
    PdfTextExtractor(document);




    final List<dynamic> results = [];





    for(int i = 0;
    i < document.pages.count;
    i++){



      final pageLines =
      extractor.extractTextLines(

        startPageIndex: i,

        endPageIndex: i,

      );





      for(final line in pageLines){



        if(line.text
            .toLowerCase()
            .contains(
            searchText.toLowerCase()
        )){



          results.add(line);



        }



      }



    }





    document.dispose();



    return results;



  }


}
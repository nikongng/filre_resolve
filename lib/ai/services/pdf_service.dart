import 'dart:io';

import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../models/pdf_chunk.dart';



class PDFService {



Future<List<PDFChunk>> extractChunks(
String path
) async {



final file = File(path);



final bytes =
await file.readAsBytes();



final document =
PdfDocument(
inputBytes: bytes
);



List<PDFChunk> chunks=[];



final pages =
document.pages.count;




for(int i=0;i<pages;i++){



final pageText =
PdfTextExtractor(document)
.extractText(
startPageIndex:i,
endPageIndex:i,
);




if(pageText.trim().isNotEmpty){


chunks.add(


PDFChunk(

text:pageText,

page:i+1,


)


);



}


}



document.dispose();



return chunks;



}





}
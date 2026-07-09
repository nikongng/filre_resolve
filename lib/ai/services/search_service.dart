import '../models/pdf_chunk.dart';



class SearchService {



PDFChunk? search(

String question,

List<PDFChunk> chunks

){


final words =
question
.toLowerCase()
.split(" ");



PDFChunk? best;


int scoreMax=0;



for(final chunk in chunks){



int score=0;



final content =
chunk.text.toLowerCase();



for(final word in words){



if(content.contains(word)){


score++;

}


}




if(score>scoreMax){


scoreMax=score;


best=chunk;


}



}



return best;



}



}
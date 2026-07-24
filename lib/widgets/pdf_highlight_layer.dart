import 'package:flutter/material.dart';

import '../models/pdf_highlight.dart';



class PdfHighlightLayer extends StatelessWidget {


final List<PdfHighlight> highlights;

final int currentPage;



const PdfHighlightLayer({

super.key,

required this.highlights,

required this.currentPage,

});




@override
Widget build(BuildContext context){


final items =
highlights
.where(
(h)=>h.page==currentPage
)
.toList();



return IgnorePointer(

child:Stack(

children:

items.map((h){


return Positioned(


left:h.bounds.left,

top:h.bounds.top,


child:AnimatedContainer(

duration:
const Duration(milliseconds:300),


width:h.bounds.width,

height:h.bounds.height,



decoration:

BoxDecoration(


color:

_color(h.type)
.withValues(alpha: .35),



borderRadius:

BorderRadius.circular(3),



border:

Border.all(

color:_color(h.type),

width:1,

),

),



),



);



}).toList(),


),

);


}




Color _color(
HighlightType type
){


switch(type){


case HighlightType.added:

return Colors.green;


case HighlightType.removed:

return Colors.red;


case HighlightType.modified:

return Colors.orange;


}



}


}
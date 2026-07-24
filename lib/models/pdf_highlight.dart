import 'package:flutter/material.dart';


class PdfHighlight {


  final int page;

  final Rect bounds;

  final HighlightType type;

  final String text;
  final String? originalText;



  PdfHighlight({

    required this.page,

    required this.bounds,

    required this.type,

    required this.text,
    this.originalText,

  });


}




enum HighlightType {

  added,

  removed,

  modified,

}
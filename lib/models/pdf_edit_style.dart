import 'dart:ui';


class PdfEditStyle {


  final String text;

  final Rect bounds;

  final double fontSize;

  final String fontFamily;

  final Color color;

  final bool bold;

  final bool italic;



  PdfEditStyle({

    required this.text,

    required this.bounds,

    this.fontSize = 12,

    this.fontFamily = "Helvetica",

    this.color = const Color(0xFF000000),

    this.bold = false,

    this.italic = false,

  });


}
import 'dart:ui';
enum DifferenceType {
  added,
  removed,
  unchanged,
}


class PdfDifference {

  final DifferenceType type;

  final String text;

  final int page;


  final double? x;
  final double? y;

  final double? width;
  final double? height;



  PdfDifference({

    required this.type,

    required this.text,

    required this.page,

    this.x,

    this.y,

    this.width,

    this.height,

  });



  bool get hasPosition =>
      x != null &&
      y != null &&
      width != null &&
      height != null;



  Rect? get bounds {

    if(!hasPosition) {
      return null;
    }


    return Rect.fromLTWH(

      x!,

      y!,

      width!,

      height!,

    );

  }

}
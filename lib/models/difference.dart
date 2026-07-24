import 'package:flutter/material.dart';



enum DifferenceType {

  added,

  removed,

  modified,

  unchanged,

}





class Difference {


  final int page;


  final DifferenceType type;


  final String description;


  final String oldText;


  final String newText;



  // Position dans le PDF

  final double? x;

  final double? y;

  final double? width;

  final double? height;






  Difference({


    required this.page,


    required this.type,


    required this.description,


    this.oldText = "",


    this.newText = "",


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
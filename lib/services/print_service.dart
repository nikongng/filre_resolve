import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:printing/printing.dart';
import 'package:pdf/pdf.dart';



class PrintService {


  static Future<void> printPdf({
    required String pdfPath,
  }) async {


    final file = File(pdfPath);



    if(!await file.exists()){

      throw Exception(
        "Le fichier PDF n'existe pas"
      );

    }



    final size =
        await file.length();



    if(size > 200 * 1024 * 1024){

      throw Exception(
        "PDF trop volumineux"
      );

    }



    final Uint8List bytes =
        await file.readAsBytes();



    await Printing.layoutPdf(

      format:
      PdfPageFormat.a4,


      onLayout:
      (_) async {

        return bytes;

      },


    );


  }


}
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../models/pdf_edit_style.dart';
import '../services/edit_pdf_service.dart';
import '../services/pdf_file_guard.dart';



class EditPdfScreen extends StatefulWidget {

  const EditPdfScreen({super.key});


  @override
  State<EditPdfScreen> createState() =>
      _EditPdfScreenState();

}




class _EditPdfScreenState extends State<EditPdfScreen> {



  String? _pdfPath;

  Uint8List? _pdfBytes;

  Uint8List? _previewBytes;



  List<TextLine> _textLines = [];



  PdfEditStyle? _selectedStyle;



  bool _editing = false;

  bool _processing = false;



  final TextEditingController _controller =
      TextEditingController();



  final FocusNode _focusNode =
      FocusNode();



  final EditPdfService _service =
      EditPdfService();



  Size? _pageSize;

  double _scale = 1;


  final int _pageIndex = 0;






  // =============================
  // CHOISIR PDF
  // =============================

  Future<void> _pickPdf() async {


    final result =
    await FilePicker.pickFiles(

      type: FileType.custom,

      allowedExtensions: ['pdf'],

      withData: false,

    );



    if(result == null) return;



    final file =
    result.files.single;

    if (file.path != null) {
      try {
        await PdfFileGuard.ensureReadable(file.path!);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
        return;
      }
    } else if ((file.bytes?.length ?? 0) > PdfFileGuard.maxInMemoryBytes) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF trop volumineux pour être chargé sur cet appareil.')),
        );
      }
      return;
    }

    if (file.path == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d’accéder au chemin du PDF.')),
        );
      }
      return;
    }

    final pdfBytes = file.bytes ?? await File(file.path!).readAsBytes();



    if (!mounted) return;
    setState(() {


      _pdfPath = file.path;

      _pdfBytes = pdfBytes;

      _previewBytes = pdfBytes;

      _selectedStyle = null;

      _editing = false;

      _textLines.clear();


    });



    await _extractText();


  }







  // =============================
  // EXTRAIRE TEXTE PDF
  // =============================

  Future<void> _extractText() async {


    if(_pdfBytes == null) {
      return;
    }



    final PdfDocument document =
    PdfDocument(

      inputBytes:_pdfBytes!,

    );



    _pageSize =
        document.pages[0].size;



    final lines =
    PdfTextExtractor(document)
        .extractTextLines(

      startPageIndex:0,

      endPageIndex:0,

    );



    document.dispose();



    if (!mounted) return;
    setState(() {

      _textLines = lines;

    });


  }







  // =============================
  // DETECTION TEXTE CLIQUE
  // =============================

  TextLine? _findText(

      Offset position,

      BoxConstraints constraints,

      ){


    if(_pageSize == null) {
      return null;
    }



    _scale =
        (constraints.maxWidth - 16)
            /
            _pageSize!.width;




    final pdfX =
        (position.dx - 8)
            /
            _scale;



    final pdfY =
        (position.dy - 8)
            /
            _scale;




    for(final line in _textLines){


      if(line.bounds.contains(

          Offset(pdfX,pdfY)

      )){


        return line;


      }


    }



    return null;


  }








  // =============================
  // SELECTION TEXTE
  // =============================

  void _selectText(TextLine line){


    setState(() {


      _selectedStyle =
          PdfEditStyle(

            text:line.text,

            bounds:line.bounds,

            fontSize:12,

            color:Colors.black,

            fontFamily:"Helvetica",

          );



      _controller.text =
          line.text;



      _editing=true;



    });



    _focusNode.requestFocus();


  }









  // =============================
  // APERCU
  // =============================

  Future<void> _updatePreview() async {


    if(_pdfBytes == null ||
        _selectedStyle == null) {
      return;
    }



    final document =
    PdfDocument(

      inputBytes:_pdfBytes!,

    );



    final page =
    document.pages[_pageIndex];



    final style =
    _selectedStyle!;




    page.graphics.drawRectangle(

      bounds:style.bounds,

      brush:
      PdfSolidBrush(

        PdfColor(
            255,
            255,
            255
        ),

      ),

    );





    page.graphics.drawString(

      _controller.text,


      PdfStandardFont(

        PdfFontFamily.helvetica,

        style.fontSize,

      ),



      bounds:style.bounds,



      brush:
      PdfSolidBrush(

        PdfColor(

          style.color.red,

          style.color.green,

          style.color.blue,

        ),

      ),

    );





    final bytes =
    Uint8List.fromList(

      await document.save(),

    );



    document.dispose();



    if (!mounted) return;
    setState(() {

      _previewBytes = bytes;

    });


  }









  // =============================
  // ENREGISTRER
  // =============================

  Future<void> _savePdf() async {


    if(_pdfPath == null ||
        _selectedStyle == null) {
      return;
    }




    setState(() {

      _processing=true;

    });





    final result =
    await _service.replaceStyledTextInPdf(

      sourcePath:_pdfPath!,

      style:_selectedStyle!,

      newText:_controller.text,

      pageIndex:_pageIndex,

    );




    if(!mounted) {
      return;
    }

    setState(() {
      _processing=false;
    });




    ScaffoldMessenger.of(context)
        .showSnackBar(

      SnackBar(

        content:Text(

          result != null

              ? "PDF enregistré"

              : "Erreur modification PDF"

        ),

      ),

    );


  }









  @override
  Widget build(BuildContext context){


    return Scaffold(


      appBar:AppBar(


        title:
        const Text(
            "Éditeur PDF"
        ),



        actions:[


          IconButton(

            onPressed:
            _processing
                ?
            null
                :
            _savePdf,


            icon:
            const Icon(
                Icons.save
            ),

          )


        ],


      ),






      body:Column(


        children:[



          Material(
            color: Theme.of(context).colorScheme.surface,
            child: ListTile(


            leading:
            const Icon(
                Icons.picture_as_pdf
            ),



            title:
            Text(

              _pdfPath == null

                  ?

              "Choisir un PDF"

                  :

              _pdfPath!.split('\\').last,

            ),



            onTap:_pickPdf,


            ),
          ),





          Expanded(


            child:

            _pdfBytes == null


                ?


            const Center(

              child:

              Text(
                  "Aucun PDF"
              ),

            )



                :



            LayoutBuilder(

              builder:(context,constraints){


                return Stack(


                  children:[




                    SfPdfViewer.memory(

                        _previewBytes ??
                            _pdfBytes!

                    ),





                    Positioned.fill(


                      child:GestureDetector(


                        behavior:
                        HitTestBehavior.translucent,



                        onDoubleTapDown:(details){



                          final line =
                          _findText(

                              details.localPosition,

                              constraints

                          );



                          if(line != null){

                            _selectText(line);

                          }



                        },


                      ),


                    )





                  ],



                );


              },


            ),


          ),






          if(_editing)


            Padding(


              padding:
              const EdgeInsets.all(12),



              child:

              TextField(


                controller:_controller,


                focusNode:_focusNode,



                decoration:

                const InputDecoration(

                  labelText:
                  "Modifier le texte",

                  border:
                  OutlineInputBorder(),

                ),



                onChanged:(value){


                  _updatePreview();


                },


              ),


            )



        ],


      ),


    );


  }

  @override
  void dispose(){

    _controller.dispose();

    _focusNode.dispose();
    super.dispose();
  }
}

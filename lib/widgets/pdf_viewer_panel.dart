import 'dart:io';
import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../models/similarity_match.dart';



class PdfViewerPanel extends StatefulWidget {


  final String path;


  final String title;


  final PdfViewerController controller;


  final PdfViewerController targetController;


  final SimilarityMatch? selectedMatch;


  final bool isSource;


  final Function(PdfPageChangedDetails)?
  onPageChanged;




  const PdfViewerPanel({

    super.key,

    required this.path,

    required this.title,

    required this.controller,

    required this.targetController,

    required this.selectedMatch,

    required this.isSource,

    this.onPageChanged,

  });






  @override
  State<PdfViewerPanel> createState() =>
      _PdfViewerPanelState();

}









class _PdfViewerPanelState
    extends State<PdfViewerPanel> {


  PdfViewerController get controller =>
      widget.controller;

  HighlightAnnotation? _activeHighlight;
  int _highlightGeneration = 0;



  @override
  void didUpdateWidget(
      PdfViewerPanel oldWidget
      ) {


    super.didUpdateWidget(oldWidget);



    if(
    oldWidget.selectedMatch !=
        widget.selectedMatch
    ){

      _removeHighlight();
      _goToSelectedMatch();

    }


  }









  void _removeHighlight() {
    _highlightGeneration++;
    final highlight = _activeHighlight;
    _activeHighlight = null;
    if (highlight != null) {
      controller.removeAnnotation(highlight);
    }
  }

  void _addHighlight(SimilarityMatch match, Rect bounds, int page) {
    final highlight = HighlightAnnotation(
      textBoundsCollection: [
        PdfTextLine(
          bounds,
          widget.isSource ? match.textA : match.textB,
          page,
        ),
      ],
    )
      ..color = Colors.red
      ..opacity = 0.45;

    _activeHighlight = highlight;
    controller.addAnnotation(highlight);
  }

  void _searchAndReveal(
    SimilarityMatch match,
    String text,
    Rect bounds,
    int page,
    int generation,
  ) {
    final query = text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (query.length < 4) return;

    final searchResult = controller.searchText(
      query.length > 160 ? query.substring(0, 160) : query,
    );
    var attempts = 0;

    late VoidCallback checkSearch;

    void finish() {
      searchResult.removeListener(checkSearch);
      if (mounted && generation == _highlightGeneration) {
        _addHighlight(match, bounds, page);
      }
    }

    checkSearch = () {
      if (!mounted || generation != _highlightGeneration) {
        searchResult.removeListener(checkSearch);
        return;
      }

      if (searchResult.hasResult) {
        if (controller.pageNumber == page ||
            attempts >= searchResult.totalInstanceCount) {
          finish();
          return;
        }
        attempts++;
        searchResult.nextInstance();
      } else if (searchResult.isSearchCompleted) {
        finish();
        return;
      }

      Future<void>.delayed(
        const Duration(milliseconds: 80),
        checkSearch,
      );
    };

    searchResult.addListener(checkSearch);
    checkSearch();
  }

  void _goToSelectedMatch(){


    final match =
        widget.selectedMatch;



    if(match == null){

      return;

    }







    final page = widget.isSource

        ? match.pageA

        : match.pageB;






    final bounds = widget.isSource

        ? match.boundsA

        : match.boundsB;







    if(page == null){

      return;

    }






    final generation = ++_highlightGeneration;
    Future.delayed(

      const Duration(milliseconds:300),

          (){

        if (!mounted || generation != _highlightGeneration) return;


        controller.jumpToPage(

          page,

        );
          if(bounds != null){
            _searchAndReveal(
              match,
              widget.isSource ? match.textA : match.textB,
              bounds,
              page,
              generation,
            );


          }
      },

    );


  }









  @override
  void dispose() {
    _removeHighlight();
    super.dispose();
  }

  Color _similarityColor(double score){



    if(score >= 0.80){

      return Colors.red;

    }



    if(score >= 0.60){

      return Colors.orange;

    }



    return Colors.green;


  }









  Widget _header(){


    return Container(


      padding:

      const EdgeInsets.symmetric(

        horizontal:15,

        vertical:10,

      ),



      decoration:

      BoxDecoration(

        color:

        Theme.of(context)

            .colorScheme

            .surfaceContainerHighest,

      ),




      child:

      Row(



        children:[



          Icon(

            Icons.picture_as_pdf,

          ),




          const SizedBox(

            width:10,

          ),




          Expanded(

            child:

            Text(

              widget.title,

              maxLines:1,

              overflow:

              TextOverflow.ellipsis,

              style:

              const TextStyle(

                fontWeight:

                FontWeight.bold,

              ),

            ),

          ),






          if(widget.selectedMatch != null)

            Container(

              padding:

              const EdgeInsets.symmetric(

                horizontal:8,

                vertical:4,

              ),

              decoration:

              BoxDecoration(

                color:

                _similarityColor(

                  widget.selectedMatch!

                      .similarity,

                ),

                borderRadius:

                BorderRadius.circular(12),

              ),



              child:

              Text(

                widget.selectedMatch!

                    .percentage,

                style:

                const TextStyle(

                  color:

                  Colors.white,

                  fontWeight:

                  FontWeight.bold,

                ),

              ),


            )





        ],
      ),
    );


  }












  @override
  Widget build(BuildContext context){



    return Card(






        margin:

        const EdgeInsets.all(6),




        child:

        Column(



          children:[



            _header(),




            Expanded(



              child:

              SfPdfViewer.file(



                File(

                  widget.path,

                ),




                controller:

                controller,





                onPageChanged:

                widget.onPageChanged,





                canShowScrollHead:

                true,





                canShowScrollStatus:

                true,





                enableTextSelection:

                true,




              ),



            ),



          ],



        ),



    );



  }



}

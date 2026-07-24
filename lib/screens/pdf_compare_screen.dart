import 'dart:async';

import 'package:flutter/material.dart';

import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../models/plagiarism_result.dart';
import '../models/similarity_match.dart';

import '../services/plagiarism_detection_engine.dart';

import '../widgets/pdf_viewer_panel.dart';



class PdfCompareScreen extends StatefulWidget {


  final String path1;


  final String path2;



  const PdfCompareScreen({

    super.key,

    required this.path1,

    required this.path2,

  });






  @override
  State<PdfCompareScreen> createState() =>
      _PdfCompareScreenState();


}









class _PdfCompareScreenState
    extends State<PdfCompareScreen>
    with SingleTickerProviderStateMixin {



  final PdfViewerController _controllerA =

  PdfViewerController();



  final PdfViewerController _controllerB =

  PdfViewerController();






  final PlagiarismDetectionEngine
  _engine =

  PlagiarismDetectionEngine();






  PlagiarismResult?
  _result;





  SimilarityMatch?
  _selectedMatch;





  bool _loading = true;





  String _status =

      "Initialisation du moteur de détection...";





  double _progress = 0;

  bool _synchronizedScrolling = true;
  double _zoomLevel = 1.0;
  final Set<PdfViewerController> _suppressedControllers =
      <PdfViewerController>{};
  final Map<PdfViewerController, Timer> _suppressionTimers =
      <PdfViewerController, Timer>{};






  late AnimationController
  _animationController;









  @override
  void initState(){


    super.initState();



    _animationController =

        AnimationController(

          vsync:this,

          duration:

          const Duration(seconds:2),

        )

          ..repeat();

    _controllerA.addListener(_syncFromA);
    _controllerB.addListener(_syncFromB);




    _startAnalysis();


  }

  void _syncFromA() {
    _syncScroll(_controllerA, _controllerB);
  }

  void _syncFromB() {
    _syncScroll(_controllerB, _controllerA);
  }

  void _syncScroll(
    PdfViewerController source,
    PdfViewerController target,
  ) {
    if (!_synchronizedScrolling) return;
    if (_suppressedControllers.contains(source)) return;

    final sourceOffset = source.scrollOffset;
    final targetOffset = target.scrollOffset;
    if ((sourceOffset.dx - targetOffset.dx).abs() < 2 &&
        (sourceOffset.dy - targetOffset.dy).abs() < 2) {
      return;
    }

    try {
      _suppressController(target);
      target.jumpTo(
        xOffset: sourceOffset.dx,
        yOffset: sourceOffset.dy,
      );
    } catch (e) {
      debugPrint('Erreur défilement synchronisé : $e');
    }

  }

  void _suppressController(PdfViewerController controller) {
    _suppressedControllers.add(controller);
    _suppressionTimers[controller]?.cancel();
    _suppressionTimers[controller] = Timer(
      const Duration(milliseconds: 140),
      () {
        _suppressedControllers.remove(controller);
        _suppressionTimers.remove(controller);
      },
    );
  }

  void _setZoom(double value) {
    final zoom = value.clamp(0.5, 4.0).toDouble();
    setState(() {
      _zoomLevel = zoom;
    });

    try {
      _controllerA.zoomLevel = zoom;
      _controllerB.zoomLevel = zoom;
    } catch (e) {
      debugPrint('Erreur zoom comparaison : $e');
    }
  }

  void _changeZoom(double amount) {
    _setZoom(_zoomLevel + amount);
  }









  Future<void> _startAnalysis() async {


    try {



      final result =

      await _engine.analyze(



        sourcePdf:

        widget.path1,



        targetPdf:

        widget.path2,





        onProgress:

            (event){



          if(!mounted) {
            return;
          }



          setState((){



            _status =

                event.message;



            _progress =

                event.progress;



          });



        },



      );








      if(!mounted) {
        return;
      }





      setState((){



        _result = result;



        _loading = false;



      });






    }

    catch(e){



      debugPrint(

          "Erreur analyse : $e"

      );



      if (!mounted) return;
      setState((){



        _loading = false;



        _status =

        "Erreur pendant l'analyse";



      });


    }


  }
    Widget _loadingView(){


    return Scaffold(



      body:

      Center(



        child:

        SizedBox(



          width:420,



          child:

          Column(



            mainAxisAlignment:

            MainAxisAlignment.center,



            children:[






              AnimatedBuilder(



                animation:

                _animationController,



                builder:

                    (context,child){



                  return Transform.rotate(



                    angle:

                    _animationController.value *

                        6.28,



                    child:

                    Container(



                      width:100,

                      height:100,



                      decoration:

                      BoxDecoration(



                        shape:

                        BoxShape.circle,



                        border:

                        Border.all(

                          width:6,

                        ),



                      ),



                      child:

                      const Icon(

                        Icons.psychology,

                        size:50,

                      ),



                    ),



                  );



                },



              ),






              const SizedBox(

                height:35,

              ),







              Text(



                _status,



                textAlign:

                TextAlign.center,



                style:

                const TextStyle(



                  fontSize:18,



                  fontWeight:

                  FontWeight.bold,



                ),



              ),






              const SizedBox(

                height:25,

              ),








              ClipRRect(



                borderRadius:

                BorderRadius.circular(20),



                child:

                LinearProgressIndicator(



                  value:

                  _progress,



                  minHeight:

                  14,



                ),



              ),






              const SizedBox(

                height:12,

              ),








              Text(



                "${(_progress*100).toStringAsFixed(0)} %",



                style:

                const TextStyle(

                  fontSize:17,

                ),



              )






            ],



          ),



        ),



      ),



    );



  }















  String _riskLevel(double score){



    if(score >= 0.80){


      return "Plagiat très probable";


    }



    if(score >=0.60){


      return "Similarité élevée";


    }




    if(score >=0.40){


      return "Similarité moyenne";


    }



    return "Faible similarité";


  }













  Color _riskColor(double score){



    if(score >=0.80){


      return Colors.red;


    }




    if(score >=0.60){


      return Colors.orange;


    }




    return Colors.green;


  }













  Widget _resultPanel(){



    if(_result == null){


      return const SizedBox();


    }





    return SizedBox(



      width:360,



      child:

      Card(



        child:

        Column(



          children:[





            Padding(



              padding:

              const EdgeInsets.all(16),




              child:

              Column(



                children:[





                  const Text(



                    "Rapport de plagiat",



                    style:

                    TextStyle(

                      fontSize:18,

                      fontWeight:

                      FontWeight.bold,

                    ),



                  ),






                  const SizedBox(

                    height:15,

                  ),








                  Text(



                    "${(_result!.globalScore*100).toStringAsFixed(1)} %",



                    style:

                    TextStyle(



                      fontSize:32,



                      fontWeight:

                      FontWeight.bold,



                      color:

                      _riskColor(

                        _result!.globalScore,

                      ),



                    ),



                  ),








                  const SizedBox(

                    height:8,

                  ),








                  Text(



                    _riskLevel(

                      _result!.globalScore,

                    ),



                    style:

                    TextStyle(



                      color:

                      _riskColor(

                        _result!.globalScore,

                      ),



                      fontWeight:

                      FontWeight.bold,



                    ),



                  ),





                ],



              ),



            ),







            const Divider(),








            Expanded(



              child:

              ListView.builder(



                itemCount:

                _result!.matches.length,



                itemBuilder:

                    (context,index){



                  final match =

                  _result!.matches[index];









                  return ListTile(



                    selected:

                    _selectedMatch == match,



                    selectedTileColor:

                    Colors.blue.withValues(alpha: .1),






                    leading:

                    CircleAvatar(



                      child:

                      Text(

                        "${index+1}",

                      ),



                    ),








                    title:

                    Text(



                      match.textA,



                      maxLines:3,



                      overflow:

                      TextOverflow.ellipsis,



                    ),








                    subtitle:

                    Text(



                      "Similarité : "

                          "${match.percentage}",



                    ),









                    onTap:(){



                      _selectMatch(match);



                    },





                  );



                },



              ),



            )







          ],



        ),



      ),



    );



  }
  void _selectMatch(
      SimilarityMatch match,
      ){

    setState((){

      _selectedMatch = match;

    });



    if(match.pageA != null){


      _suppressController(_controllerA);
      _controllerA.jumpToPage(

        match.pageA!,

      );


    }





    if(match.pageB != null){


      _suppressController(_controllerB);
      _controllerB.jumpToPage(

        match.pageB!,

      );


    }


  }









  void _syncPage(

      PdfPageChangedDetails details,

      PdfViewerController source,

      PdfViewerController target,

      ){



    if (!_synchronizedScrolling ||
        _suppressedControllers.contains(source)) {
      return;
    }
    if (target.pageNumber == details.newPageNumber) return;

    _suppressController(target);
    target.jumpToPage(details.newPageNumber);
    final offset = source.scrollOffset;
    target.jumpTo(xOffset: offset.dx, yOffset: offset.dy);



  }












  Widget _viewer(

      String path,

      String title,

      PdfViewerController controller,

      PdfViewerController target,

      bool source,

      ){



    return Expanded(



      child:

      PdfViewerPanel(



        path:path,



        title:title,



        controller:controller,



        targetController:target,



        selectedMatch:_selectedMatch,



        isSource:source,



        onPageChanged:

            (details){



          _syncPage(

            details,

            controller,

            target,

          );



        },



      ),



    );



  }













  @override
  Widget build(BuildContext context){



    if(_loading){


      return _loadingView();


    }






    if(_result == null){


      return Scaffold(



        body:

        Center(



          child:

          Text(

            _status,

          ),



        ),



      );


    }









    return Scaffold(



      appBar:

      AppBar(



        title:

        const Text(

          "Détection de plagiat PDF",

        ),






        actions:[

          IconButton(
            icon: const Icon(Icons.remove),
            tooltip: 'Réduire le zoom',
            onPressed: _zoomLevel > 0.5
                ? () => _changeZoom(-0.25)
                : null,
          ),
          InkWell(
            onTap: () => _setZoom(1.0),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text('${(_zoomLevel * 100).round()}%'),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Augmenter le zoom',
            onPressed: _zoomLevel < 4.0
                ? () => _changeZoom(0.25)
                : null,
          ),

          IconButton(
            icon: Icon(
              _synchronizedScrolling ? Icons.link : Icons.link_off,
            ),
            tooltip: _synchronizedScrolling
                ? 'Désactiver le défilement synchronisé'
                : 'Activer le défilement synchronisé',
            onPressed: () {
              setState(() {
                _synchronizedScrolling = !_synchronizedScrolling;
              });
            },
          ),



          Padding(



            padding:

            const EdgeInsets.only(

              right:20,

            ),



            child:

            Center(



              child:

              Text(



                "Score : "

                    "${(_result!.globalScore*100).toStringAsFixed(1)} %",



                style:

                const TextStyle(



                  fontWeight:

                  FontWeight.bold,



                ),



              ),



            ),



          )




        ],



      ),







      body:

      Row(



        children:[





          _viewer(



            widget.path1,



            "Document source",



            _controllerA,



            _controllerB,



            true,



          ),






          const VerticalDivider(



            width:2,

            thickness:2,



          ),






          _viewer(



            widget.path2,



            "Document analysé",



            _controllerB,



            _controllerA,



            false,



          ),






          _resultPanel(),





        ],



      ),



    );



  }













  @override
  void dispose(){



    _controllerA.removeListener(_syncFromA);
    _controllerB.removeListener(_syncFromB);
    for (final timer in _suppressionTimers.values) {
      timer.cancel();
    }
    _suppressionTimers.clear();
    _suppressedControllers.clear();
    _animationController.dispose();



    _controllerA.dispose();



    _controllerB.dispose();



    super.dispose();



  }



}

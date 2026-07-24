import 'package:flutter/material.dart';

import '../models/difference.dart';


class DiffSidebar extends StatefulWidget {

  final List<Difference> differences;

  final Function(int page) onSelect;


  const DiffSidebar({

    super.key,

    required this.differences,

    required this.onSelect,

  });


  @override
  State<DiffSidebar> createState() =>
      _DiffSidebarState();

}





class _DiffSidebarState extends State<DiffSidebar> {


  String filter = "Tous";





  List<Difference> get filtered {


    switch(filter){


      case "Ajouts":

        return widget.differences
            .where(
                (d)=>
            d.type ==
                DifferenceType.added
        )
            .toList();



      case "Suppressions":

        return widget.differences
            .where(
                (d)=>
            d.type ==
                DifferenceType.removed
        )
            .toList();




      case "Modifications":

        return widget.differences
            .where(
                (d)=>
            d.type ==
                DifferenceType.modified
        )
            .toList();




      case "Identiques":

        return widget.differences
            .where(
                (d)=>
            d.type ==
                DifferenceType.unchanged
        )
            .toList();



      default:

        return widget.differences;

    }


  }







  int count(DifferenceType type){


    return widget.differences
        .where(
            (d)=>d.type == type
    )
        .length;


  }









  @override
  Widget build(BuildContext context){


    final theme =
    Theme.of(context);



    return Container(

      decoration: BoxDecoration(

        color:
        theme.colorScheme.surface,


        borderRadius:
        BorderRadius.circular(16),


        border:

        Border.all(

          color:
          theme.dividerColor,

        ),

      ),



      child: Column(

        children:[



          Padding(

            padding:
            const EdgeInsets.all(16),


            child: Column(

              crossAxisAlignment:
              CrossAxisAlignment.start,


              children:[


                const Text(

                  "Comparaison PDF",

                  style:

                  TextStyle(

                    fontWeight:
                    FontWeight.bold,

                    fontSize:18,

                  ),

                ),



                const SizedBox(height:12),




                _statCard(

                  "Modifications",

                  count(
                      DifferenceType.modified
                  ),

                  Colors.orange,

                ),




                _statCard(

                  "Ajouts",

                  count(
                      DifferenceType.added
                  ),

                  Colors.green,

                ),




                _statCard(

                  "Suppressions",

                  count(
                      DifferenceType.removed
                  ),

                  Colors.red,

                ),




                _statCard(

                  "Identiques",

                  count(
                      DifferenceType.unchanged
                  ),

                  Colors.grey,

                ),



              ],

            ),

          ),






          const Divider(),







          SizedBox(

            height:45,


            child: ListView(

              scrollDirection:
              Axis.horizontal,


              padding:

              const EdgeInsets.symmetric(
                  horizontal:8
              ),



              children:[


                _filterButton("Tous"),


                _filterButton("Modifications"),


                _filterButton("Ajouts"),


                _filterButton("Suppressions"),


                _filterButton("Identiques"),



              ],


            ),

          ),






          const Divider(),







          Expanded(


            child:

            filtered.isEmpty


                ?


            const Center(

              child:

              Text(
                  "Aucune différence"
              ),

            )



                :



            ListView.builder(

              itemCount:
              filtered.length,



              itemBuilder:
                  (context,index){



                final diff =
                filtered[index];



                return _differenceCard(
                    diff
                );



              },


            ),


          )



        ],


      ),


    );


  }









  Widget _statCard(

      String title,

      int value,

      Color color,

      ){



    return Container(


      margin:

      const EdgeInsets.only(
          bottom:8
      ),


      padding:

      const EdgeInsets.all(10),



      decoration:

      BoxDecoration(

        color:
        color.withValues(alpha: .12),


        borderRadius:

        BorderRadius.circular(12),

      ),




      child: Row(


        mainAxisAlignment:

        MainAxisAlignment.spaceBetween,



        children:[



          Text(title),



          CircleAvatar(

            radius:14,


            backgroundColor:
            color,


            child:

            Text(

              value.toString(),

              style:

              const TextStyle(

                color:
                Colors.white,

                fontSize:12,

              ),

            ),

          )



        ],



      ),



    );


  }









  Widget _filterButton(String text){


    return Padding(

      padding:

      const EdgeInsets.symmetric(
          horizontal:4
      ),



      child: ChoiceChip(


        label:
        Text(text),



        selected:
        filter == text,



        onSelected:(_){


          setState((){

            filter=text;

          });


        },


      ),

    );


  }









  Widget _differenceCard(
      Difference diff
      ){



    final info =
    _typeInfo(diff.type);




    return Card(


      margin:

      const EdgeInsets.symmetric(

          horizontal:10,

          vertical:5

      ),



      child: InkWell(


        borderRadius:

        BorderRadius.circular(12),



        onTap:(){

          widget.onSelect(
              diff.page
          );


        },



        child: Padding(

          padding:

          const EdgeInsets.all(12),



          child: Column(

            crossAxisAlignment:

            CrossAxisAlignment.start,



            children:[



              Row(

                children:[



                  Text(

                    info.icon,

                    style:

                    const TextStyle(
                        fontSize:18
                    ),

                  ),




                  const SizedBox(width:8),




                  Text(

                    info.title,

                    style:

                    TextStyle(

                      fontWeight:
                      FontWeight.bold,

                      color:
                      info.color,

                    ),

                  ),


                ],

              ),




              const SizedBox(height:8),



              Text(

                "Page ${diff.page}",

                style:

                const TextStyle(
                    fontSize:12
                ),

              ),




              const SizedBox(height:6),




              Text(

                diff.description,

                maxLines:3,

                overflow:
                TextOverflow.ellipsis,

              ),



            ],

          ),

        ),


      ),


    );


  }









  _DiffInfo _typeInfo(
      DifferenceType type
      ){



    switch(type){



      case DifferenceType.added:

        return _DiffInfo(

          "Ajout",

          "🟢",

          Colors.green,

        );




      case DifferenceType.removed:

        return _DiffInfo(

          "Suppression",

          "🔴",

          Colors.red,

        );




      case DifferenceType.modified:

        return _DiffInfo(

          "Modification",

          "🟠",

          Colors.orange,

        );





      case DifferenceType.unchanged:

        return _DiffInfo(

          "Identique",

          "⚪",

          Colors.grey,

        );



    }


  }



}







class _DiffInfo {


  final String title;

  final String icon;

  final Color color;



  _DiffInfo(

      this.title,

      this.icon,

      this.color,

      );


}
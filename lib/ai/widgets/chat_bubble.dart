import 'package:flutter/material.dart';
import 'package:flutter/services.dart';



class ChatBubble extends StatefulWidget {


  final String message;

  final bool isUser;



  const ChatBubble({

    super.key,

    required this.message,

    required this.isUser,

  });



  @override
  State<ChatBubble> createState()
      => _ChatBubbleState();


}





class _ChatBubbleState extends State<ChatBubble>
    with SingleTickerProviderStateMixin {



  bool copied = false;


  late AnimationController _animationController;

  late Animation<double> _animation;




  @override
  void initState(){


    super.initState();



    _animationController =
        AnimationController(

          vsync:this,

          duration:
          const Duration(
              milliseconds:300
          ),

        );



    _animation =
        CurvedAnimation(

          parent:_animationController,

          curve:Curves.easeOut,

        );



    _animationController.forward();



  }






  @override
  void dispose(){


    _animationController.dispose();


    super.dispose();


  }







  void copyMessage(){


    Clipboard.setData(

      ClipboardData(

        text:widget.message,

      ),

    );



    setState((){


      copied=true;


    });



    Future.delayed(

      const Duration(seconds:2),

          (){


        if(mounted){


          setState((){


            copied=false;


          });


        }


      },

    );


  }







  @override
  Widget build(BuildContext context){



    return FadeTransition(


      opacity:_animation,


      child:Padding(



        padding:
        const EdgeInsets.symmetric(

          horizontal:16,

          vertical:8,

        ),



        child:Row(



          crossAxisAlignment:
          CrossAxisAlignment.start,



          mainAxisAlignment:

          widget.isUser

              ?

          MainAxisAlignment.end

              :

          MainAxisAlignment.start,



          children:[




            if(!widget.isUser)

              _aiAvatar(),





            if(!widget.isUser)

              const SizedBox(
                  width:10
              ),





            Flexible(



              child:Column(



                crossAxisAlignment:

                widget.isUser

                    ?

                CrossAxisAlignment.end

                    :

                CrossAxisAlignment.start,



                children:[





                  Container(



                    padding:
                    const EdgeInsets.all(16),



                    decoration:
                    BoxDecoration(



                      color:

                      widget.isUser

                          ?

                      const Color(
                          0xff2563EB
                      )

                          :

                      Colors.white,





                      borderRadius:
                      BorderRadius.only(



                        topLeft:
                        const Radius.circular(22),



                        topRight:
                        const Radius.circular(22),



                        bottomLeft:
                        Radius.circular(

                          widget.isUser

                              ?

                          22

                              :

                          5,

                        ),



                        bottomRight:
                        Radius.circular(

                          widget.isUser

                              ?

                          5

                              :

                          22,

                        ),



                      ),



                      boxShadow:[



                        BoxShadow(



                          color:
                          Colors.black12,



                          blurRadius:10,



                          offset:
                          const Offset(0,4),



                        )



                      ],



                    ),






                    child:
                    SelectableText(



                      widget.message,



                      toolbarOptions:
                      const ToolbarOptions(



                        copy:true,

                        selectAll:true,



                      ),



                      style:
                      TextStyle(



                        fontSize:15,



                        height:1.5,



                        color:



                        widget.isUser

                            ?

                        Colors.white

                            :

                        Colors.black87,



                      ),



                    ),



                  ),





                  if(!widget.isUser)

                    const SizedBox(
                        height:6
                    ),





                  if(!widget.isUser)

                    _copyButton(),




                ],



              ),



            ),





            if(widget.isUser)

              const SizedBox(
                  width:10
              ),





            if(widget.isUser)

              _userAvatar(),





          ],



        ),



      ),



    );


  }








  Widget _aiAvatar(){



    return Container(


      width:42,

      height:42,


      decoration:
      BoxDecoration(



        shape:
        BoxShape.circle,



        gradient:
        const LinearGradient(



          colors:[



            Color(0xff2563EB),

            Color(0xff7C3AED),



          ],



        ),



      ),




      child:
      const Icon(



        Icons.smart_toy,



        color:
        Colors.white,



      ),



    );



  }







  Widget _userAvatar(){


    return const CircleAvatar(



      radius:21,



      backgroundColor:
      Color(0xffE5E7EB),



      child:
      Icon(

        Icons.person,

      ),



    );


  }








  Widget _copyButton(){



    return InkWell(



      onTap:
      copyMessage,



      borderRadius:
      BorderRadius.circular(20),



      child:Container(



        padding:
        const EdgeInsets.symmetric(

          horizontal:10,

          vertical:5,

        ),



        decoration:
        BoxDecoration(



          color:
          Colors.white,



          borderRadius:
          BorderRadius.circular(20),



          border:
          Border.all(

            color:
            Colors.black12,

          ),



        ),



        child:Row(



          mainAxisSize:
          MainAxisSize.min,



          children:[



            Icon(



              copied

                  ?

              Icons.check

                  :

              Icons.copy,



              size:15,



              color:

              copied

                  ?

              Colors.green

                  :

              Colors.grey,



            ),




            const SizedBox(width:5),




            Text(



              copied

                  ?

              "Copié"

                  :

              "Copier",



              style:
              TextStyle(



                fontSize:12,



                color:

                copied

                    ?

                Colors.green

                    :

                Colors.grey,



              ),



            )



          ],



        ),



      ),



    );



  }




}
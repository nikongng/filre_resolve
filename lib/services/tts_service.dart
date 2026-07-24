import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';



class TTSService {


  final FlutterTts _tts = FlutterTts();


  bool _initialized = false;

  String _currentText = "";

  String get currentText => _currentText;

  bool _isPaused = false;
  


  final List<String> _sentences = [];


  int _currentSentence = 0;


  String _currentLanguage = "fr";

  final List<String> _chunkedSentences = [];
  int _chunkedIndex = 0;
  int _chunkedGeneration = 0;
  bool _chunkedRunning = false;
  Completer<void>? _chunkedCompleter;
  Completer<void>? _sentenceCompleter;




  // =====================================================
  // INITIALISATION
  // =====================================================


  Future<void> init() async {


    if(_initialized) return;



    try {


      await _tts.setVolume(1.0);


      await _tts.setSpeechRate(0.55);


      await _tts.setPitch(1.0);



      // Gestion file d'attente Windows

      await _tts.setQueueMode(0);



      if(Platform.isWindows){

        await _tts.awaitSpeakCompletion(
          true
        );

      }

      await _tts.awaitSpeakCompletion(true);




      _initialized = true;



      debugPrint(
        "✅ TTS initialisé"
      );



    }
    catch(e){


      debugPrint(
        "Erreur initialisation TTS : $e"
      );


    }


  }






  // =====================================================
  // VITESSE DE LECTURE
  // =====================================================


  Future<void> setSpeed(
      double speed
  ) async {


    await init();


    await _tts.setSpeechRate(
      speed
    );


    debugPrint(
      "Vitesse TTS : $speed"
    );


  }






  // =====================================================
  // CONFIGURATION LANGUE
  // =====================================================


  Future<void> configureLanguage(
      String lang
  ) async {


    await init();


    _currentLanguage = lang;



    String locale;



    switch(lang){


      case "fr":

        locale="fr-FR";

        break;



      case "en":

        locale="en-US";

        break;



      case "es":

        locale="es-ES";

        break;



      case "de":

        locale="de-DE";

        break;



      default:

        locale="fr-FR";


    }




    try{


      await _tts.setLanguage(
        locale
      );



      debugPrint(
        "Langue TTS configurée : $locale"
      );



      await _chooseVoice(
        lang,
        locale
      );


    }
    catch(e){


      debugPrint(
        "Erreur langue TTS : $e"
      );


    }
  }
    // =====================================================
  // SELECTION VOIX WINDOWS
  // =====================================================


  Future<void> _chooseVoice(
      String lang,
      String targetLocale
  ) async {


    try {


      final voices =
          await _tts.getVoices;



      if(voices is! List){

        debugPrint(
          "Liste voix indisponible"
        );

        return;
      }





      Map<String,String>? selectedVoice;




      // Affichage debug

      for(final voice in voices){


        if(voice is Map){


          debugPrint(
            "VOICE : "
            "${voice["name"]} / "
            "${voice["locale"]}"
          );


        }


      }







      // =================================================
      // PRIORITE 1 : langue exacte
      // =================================================


      for(final voice in voices){


        if(voice is Map){


          final locale =
          voice["locale"]
          .toString()
          .replaceAll("_","-")
          .toLowerCase();



          if(locale ==
              targetLocale.toLowerCase()){


            selectedVoice={


              "name":
              voice["name"].toString(),



              "locale":
              voice["locale"].toString()



            };


            break;


          }


        }


      }







      // =================================================
      // PRIORITE 2 : code langue
      // =================================================


      if(selectedVoice==null){


        for(final voice in voices){


          if(voice is Map){


            final locale =
            voice["locale"]
            .toString()
            .replaceAll("_","-")
            .toLowerCase();



            if(locale.startsWith(
                lang.toLowerCase()
            )){


              selectedVoice={


                "name":
                voice["name"].toString(),



                "locale":
                voice["locale"].toString()



              };


              break;


            }


          }


        }


      }







      if(selectedVoice!=null){



        await _tts.setVoice(
          selectedVoice
        );



        debugPrint(

          "✅ Voix sélectionnée : "
          "${selectedVoice["name"]}"

        );


      }
      else{


        debugPrint(

          "⚠️ Aucune voix trouvée pour $lang"

        );


      }



    }
    catch(e){


      debugPrint(
        "Erreur sélection voix : $e"
      );


    }


  }









  // =====================================================
  // DECOUPAGE TEXTE LONG PDF
  // =====================================================


  List<String> _splitText(
      String text
  ){



    if(text.trim().isEmpty){

      return [];

    }




    final parts =
    text
        .replaceAll("\n", " ")
        .split(
        RegExp(
          r'(?<=[.!?])\s+'
        )
    );




    return parts
        .map(
          (e)=>e.trim()
    )
        .where(
            (e)=>e.isNotEmpty
    )
        .toList();


  }









  // =====================================================
  // LECTURE TEXTE LONG
  // =====================================================


Future<void> speak(
    String text,
    String lang
) async {


  if(text.trim().isEmpty) {
    return;
  }



  await configureLanguage(lang);



  _currentText =
      _prepareText(text);



  await _tts.stop();



  _isPaused=false;



  // découpage phrases
  final sentences =
      _currentText.split(
        RegExp(
          r'(?<=[.!?])\s+'
        )
      );



  for(final sentence in sentences){


    if(sentence.trim().isEmpty) {
      continue;
    }



    if(_isPaused) {
      break;
    }
    await _tts.speak(
      sentence.trim()
    );
    await Future.delayed(
      const Duration(
        milliseconds:300
      )
    );

  }
}
Future<void> pause() async {

  try{

    await _tts.pause();

    _isPaused=true;


  }catch(e){

    debugPrint(
      "Pause TTS impossible : $e"
    );

  }

}

  Future<void> _speakNext() async {



    if(_currentSentence >=
        _sentences.length){


      return;

    }






    final sentence =
        _sentences[_currentSentence];



    _currentSentence++;





    await _tts.speak(
        sentence
    );
  }
  // =====================================================
  // CONTROLE LECTURE
  // =====================================================

  Future<void> speakChunked(String text, String lang) async {
    if (text.trim().isEmpty) return;

    await init();
    await configureLanguage(lang);
    await stop();

    _currentText = _prepareText(text);
    _sentences.clear();
    _chunkedSentences
      ..clear()
      ..addAll(_splitText(_currentText).expand(_splitLongSentence));
    _chunkedIndex = 0;
    _isPaused = false;
    final generation = ++_chunkedGeneration;
    final completer = Completer<void>();
    _chunkedCompleter = completer;
    _runChunked(generation);
    await completer.future;
  }

  List<String> _splitLongSentence(String sentence) {
    const maxLength = 280;
    if (sentence.length <= maxLength) return [sentence];

    final words = sentence.split(RegExp(r'\s+'));
    final chunks = <String>[];
    var buffer = StringBuffer();
    for (final word in words) {
      if (buffer.length + word.length + 1 > maxLength && buffer.length > 0) {
        chunks.add(buffer.toString().trim());
        buffer = StringBuffer();
      }
      buffer.write('$word ');
    }
    if (buffer.length > 0) chunks.add(buffer.toString().trim());
    return chunks;
  }

  Future<void> _runChunked(int generation) async {
    if (_chunkedRunning) return;
    _chunkedRunning = true;

    try {
      while (generation == _chunkedGeneration &&
          !_isPaused &&
          _chunkedIndex < _chunkedSentences.length) {
        final sentence = _chunkedSentences[_chunkedIndex];
        final sentenceCompleter = Completer<void>();
        _sentenceCompleter = sentenceCompleter;
        await _tts.speak(sentence);
        await sentenceCompleter.future.timeout(const Duration(minutes: 2));
        _sentenceCompleter = null;
        if (generation != _chunkedGeneration || _isPaused) break;
        _chunkedIndex++;
        await Future<void>.delayed(const Duration(milliseconds: 120));
      }

      if (generation == _chunkedGeneration &&
          !_isPaused &&
          _chunkedIndex >= _chunkedSentences.length) {
        _completeChunked();
      }
    } catch (e) {
      debugPrint('Erreur lecture TTS : $e');
      _completeChunked();
    } finally {
      _chunkedRunning = false;
    }
  }

  Future<void> resumeChunked() async {
    if (_chunkedCompleter == null || _chunkedCompleter!.isCompleted) return;
    _isPaused = false;
    if (_chunkedRunning) {
      await _tts.stop();
      _chunkedRunning = false;
    }
    final generation = ++_chunkedGeneration;
    _runChunked(generation);
  }

  void _completeChunked() {
    final completer = _chunkedCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
  }

Future<void> resume() async {


  try{


    _isPaused=false;


    await _tts.speak(
      _currentText
    );


  }catch(e){

    debugPrint(
      "Reprise TTS impossible : $e"
    );

  }


}
  Future<void> nextSentence() async {


    try {


      await _tts.stop();



      await _speakNext();



      debugPrint(
        "⏩ Phrase suivante"
      );


    }
    catch(e){


      debugPrint(
        "Erreur phrase suivante : $e"
      );


    }


  }









  // =====================================================
  // STOP COMPLET
  // =====================================================
Future<void> stop() async {

  _isPaused=true;

  _chunkedGeneration++;
  _completeChunked();

  await _tts.stop();
}
  Future<void> selectVoice(
      String voiceName,
      String locale
  ) async {
    try{
      await _tts.setVoice({
        "name": voiceName,
        "locale": locale
      });
      debugPrint(

        "🎙 Nouvelle voix : $voiceName"
      );
    }
    catch(e){


      debugPrint(
        "Erreur changement voix : $e"
      );


    }


  }









  // =====================================================
  // CALLBACKS
  // =====================================================


  void setStartCallback(
      VoidCallback callback
  ){


    _tts.setStartHandler(
        callback
    );


  }






  void setCompleteCallback(
      VoidCallback callback
  ){


    _tts.setCompletionHandler(() async {

      if (_chunkedRunning) {
        final completer = _sentenceCompleter;
        if (completer != null && !completer.isCompleted) {
          completer.complete();
        }
        return;
      }


      callback();



      // Continuer automatiquement
      if(!_isPaused &&
          _currentSentence <
              _sentences.length){



        await _speakNext();



      }


    });


  }









  void setErrorCallback(
      Function(String) callback
  ){


    _tts.setErrorHandler(
        (dynamic error){


      callback(
          error.toString()
      );


    });


  }









  // Compatibilité avec ton ancien code


  void setStartHandler(
      VoidCallback callback
  ){

    setStartCallback(
        callback
    );

  }




  void setCompletionHandler(
      VoidCallback callback
  ){

    setCompleteCallback(
        callback
    );

  }




  void setErrorHandler(
      Function(dynamic) callback
  ){

    _tts.setErrorHandler(
        callback
    );

  }
String _prepareText(String text){

  String clean = text;


  // supprimer espaces multiples
  clean = clean.replaceAll(
      RegExp(r'\s+'),
      ' '
  );


  // corriger espaces avant ponctuation
  clean = clean.replaceAll(
      RegExp(r'\s+([,.!?;:])'),
      r'$1'
  );
  // transformer les sauts de lignes PDF
  clean = clean.replaceAll(
      '\n',
      ' '
  );
  // pause naturelle après titres
  clean = clean.replaceAll(
      RegExp(r'(Chapitre|Section|Conclusion|Introduction)'),
      '\n\$1'
  );
  return clean.trim();
}

}

import 'dart:io';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sync_pdf;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import '../env_config.dart';
import '../services/tts_service.dart';
import '../ai/services/gemini_service.dart';
import '../ai/widgets/chat_bubble.dart';
import '../services/pdf_file_guard.dart';

class AIAssistantConsole extends StatefulWidget {
  final String pdfPath;
  final int currentPage;
  final PdfViewerController viewerController;

  const AIAssistantConsole({
    super.key,
    required this.pdfPath,
    required this.currentPage,
    required this.viewerController,
  });

  @override
  State<AIAssistantConsole> createState() => _AIAssistantConsoleState();
}

class _AIAssistantConsoleState extends State<AIAssistantConsole> with WidgetsBindingObserver {

  // =====================================================
  // API GEMINI
  // =====================================================
  String get _apiKey {
    try {
      final key = dotenv.env["GEMINI_API_KEY"];
      if(key != null && key.isNotEmpty){
        return key;
      }
    } catch(_) {}
    return EnvConfig.geminiApiKey;
  }

  // =====================================================
  // SERVICES
  // =====================================================
  final TTSService _tts = TTSService();

  // =====================================================
  // CONTROLEURS
  // =====================================================
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // =====================================================
  // MESSAGES
  // =====================================================
  final List<Map<String,String>> _messages = [];

  // =====================================================
  // ETATS
  // =====================================================
  bool _loading = true;
  bool _online = false;
  bool _isSpeaking = false;
  bool _isPaused = false;
  final bool _verbose = true;
  String _pdfText = "";
  final Map<int,String> _pagesText = {};
  int _requestId = 0;

  // =====================================================
  // EXTRACTION
  // =====================================================
  int _totalPages = 0;
  int _currentExtractedPage = 0;
  String _language = "fr";

  @override
  void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeTTS();
    _initializeAssistant();
  }

  @override
  void dispose(){
    _requestId++;
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    _scrollController.dispose();
    _tts.stop();
    super.dispose();
  }

  Future<void> _initializeTTS() async {
    _tts.setStartCallback((){
      if(mounted){
        setState((){
          _isSpeaking=true;
        });
      }
    });
    _tts.setCompleteCallback((){
      if(mounted){
        setState((){
          _isSpeaking=false;
        });
      }
    });
    _tts.setErrorCallback((error){
      debugPrint("Erreur TTS : $error");
      if(mounted){
        setState((){
          _isSpeaking=false;
        });
      }
    });
    await _tts.init();
  }

  @override
  void didChangeMetrics(){
    _scrollBottom();
  }

  void _scrollBottom(){
    Future.delayed(
      const Duration(milliseconds:200),
      (){
        if(_scrollController.hasClients){
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds:300),
            curve: Curves.easeOut,
          );
        }
      }
    );
  }

  // =====================================================
  // INITIALISATION ASSISTANT
  // =====================================================
  Future<void> _initializeAssistant() async {
    try {
      final connection = await Connectivity().checkConnectivity();
      if(!mounted) return;

      setState(() {
        _online = !connection.contains(ConnectivityResult.none) && _apiKey.isNotEmpty;
      });

      await _extractPDF();

      if(!mounted) return;

      setState(() {
        _loading = false;
        _messages.add({
          "role":"ai",
          "text": """
Bonjour 👋

Votre document PDF est analysé.

Langue détectée :
${_language.toUpperCase()}

Vous pouvez poser vos questions.
"""
        });
      });

      _scrollBottom();

    } catch(e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _messages.add({
          "role":"ai",
          "text": "Erreur analyse PDF : $e"
        });
      });
    }
  }

  // =====================================================
  // EXTRACTION PDF
  // =====================================================
  Future<void> _extractPDF() async {
    await PdfFileGuard.ensureReadable(widget.pdfPath);
    final bytes = await File(widget.pdfPath).readAsBytes();
    final document = sync_pdf.PdfDocument(inputBytes: bytes);
    final extractor = sync_pdf.PdfTextExtractor(document);

    _totalPages = document.pages.count;
    const maxExtractedChars = 100000;
    final fullText = StringBuffer();

    for(int i = 0; i < _totalPages; i++){
      if (fullText.length >= maxExtractedChars) break;
      final text = extractor.extractText(
        startPageIndex: i,
        endPageIndex: i,
      );

      final remaining = maxExtractedChars - fullText.length;
      final pageText = text.length > remaining
          ? text.substring(0, remaining)
          : text;

      _pagesText[i+1] = pageText;
      fullText.write("""

--- PAGE ${i+1} ---

$pageText

""");

      _currentExtractedPage = i + 1;
      if(mounted){
        setState((){});
      }
      await Future.delayed(const Duration(milliseconds:5));
    }

    _pdfText = fullText.toString();

    final sample = _pdfText.length > 5000
      ? _pdfText.substring(0, 5000)
      : _pdfText;

    _language = _detectLanguage(sample);

    document.dispose();
  }

  // =====================================================
  // DETECTION LANGUE OFFLINE
  // =====================================================
  String _detectLanguage(String text){
    final value = text.toLowerCase();
    final scores = {
      "fr": 0,
      "en": 0,
      "es": 0,
      "de": 0,
    };

    final words = {
      "fr": [" le ", " la ", " les ", " de ", " et ", " pour "],
      "en": [" the ", " and ", " of ", " is "],
      "es": [" el ", " los ", " para "],
      "de": [" der ", " die ", " und "]
    };

    words.forEach((lang, list) {
      for(final w in list){
        scores[lang] = scores[lang]! + RegExp(w).allMatches(value).length;
      }
    });

    String result = "fr";
    int max = 0;

    scores.forEach((key, value) {
      if(value > max){
        max = value;
        result = key;
      }
    });

    debugPrint("Langue détectée : $result");
    return result;
  }

  // =====================================================
  // LECTURE VOCALE PAGE COURANTE
  // =====================================================
  Future<void> _readCurrentPage() async {
    final page = _safePageNumber();
    final text = _pagesText[page] ?? "";

    if(text.trim().isEmpty){
      _showWarningMessage("Cette page ne contient aucun texte lisible.");
      return;
    }

    if(mounted){
      setState((){
        _isSpeaking = true;
        _isPaused = false;
      });
    }

    try{
      await _tts.speakChunked(text, _language);
    } finally {
      if(mounted){
        setState((){
          _isSpeaking = false;
          _isPaused = false;
        });
      }
    }
  }

  Future<void> _stopReading() async {
    await _tts.stop();
    if(mounted){
      setState((){
        _isSpeaking = false;
        _isPaused = false;
      });
    }
  }

  Future<void> _pauseReading() async {
    await _tts.pause();
    if(mounted){
      setState((){
        _isPaused = true;
      });
    }
  }

  Future<void> _resumeReading() async {
    await _tts.resumeChunked();
    if(mounted){
      setState((){
        _isPaused = false;
      });
    }
  }

  // =====================================================
  // INTENTIONS SPECIALES
  // =====================================================
  Future<String?> _handleSpecialIntents(String question) async {
    final q = question.toLowerCase().trim();

    // Salutation
    if(RegExp(r"\b(bonjour|salut|hello|hey|bonsoir)\b").hasMatch(q)){
      return """
Bonjour 👋

Je suis votre assistant IA PDF.

Je peux analyser votre document,
répondre aux questions,
faire un résumé et lire les pages.
""";
    }

    // Identité
    if(RegExp(r"(qui es-tu|présente toi|ton nom)").hasMatch(q)){
      return """
Je suis Assistant IA PDF 🤖

Fonctions disponibles :

• Analyse du contenu PDF
• Recherche intelligente
• Résumé automatique
• Extraction des points clés
• Lecture vocale
• Navigation dans le document
""";
    }

    // Informations fichier
    if(RegExp(r"(taille|poids|volume|mo|ko|mb)").hasMatch(q)){
      final size = File(widget.pdfPath).lengthSync();
      final mb = size / (1024*1024);

      return """
📁 Informations document

Taille :
${mb.toStringAsFixed(2)} Mo

Pages :
${_pagesText.length}

Langue :
${_language.toUpperCase()}

Texte extrait :
${_pdfText.isEmpty ? "Non" : "Oui"}
""";
    }

    // Première page
    if(RegExp(r"(première page|premier page|début|start)").hasMatch(q)){
      _safeJumpToPage(1);
      return "📖 Navigation vers la première page.";
    }

    // Dernière page
    if(RegExp(r"(dernière page|fin|end)").hasMatch(q)){
      _safeJumpToPage(_safePageCount());
      return "📖 Navigation vers la dernière page.";
    }

    // Page précise
    final pageMatch = RegExp(r"page\s*(\d+)").firstMatch(q);
    if(pageMatch != null){
      final page = int.tryParse(pageMatch.group(1)!);
      if(page != null){
        if(page >=1 && page <= _pagesText.length){
          _safeJumpToPage(page);
          final preview = _pagesText[page] ?? "";
          return """
📖 Page $page

${preview.length > 500 ? preview.substring(0,500) : preview}
""";
        }
      }
    }
    return null;
  }

  // =====================================================
  // ENVOI MESSAGE
  // =====================================================
  Future<void> _sendMessage(String question) async {
    if(question.trim().isEmpty) return;
    final requestId = ++_requestId;

    setState(() {
      _messages.add({
        "role": "user",
        "text": question
      });
      _loading = true;
    });

    _controller.clear();
    _scrollBottom();

    try {
      String answer;
      final special = await _handleSpecialIntents(question);
      if (!mounted || requestId != _requestId) return;

      if(special != null){
        answer = special;
      }
      else if(_online){
        try{
          answer = await _askGemini(question);
          if (!mounted || requestId != _requestId) return;
        } catch(e) {
          _online = false;
          answer = """
🌐 Gemini indisponible.

Analyse locale :

${_searchOffline(question)}
""";
        }
      } else {
        answer = _searchOffline(question);
      }

      answer = _stripStars(answer);

      if(!mounted) return;

      if (!mounted || requestId != _requestId) return;
      setState(() {
        _messages.add({
          "role": "ai",
          "text": answer
        });
      });

      _scrollBottom();

    } catch(e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _messages.add({
          "role": "ai",
          "text": "Erreur : $e"
        });
      });
    } finally {
      if(mounted && requestId == _requestId){
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =====================================================
  // GEMINI
  // =====================================================
  Future<String> _askGemini(String question) async {
    final words = question.toLowerCase().split(" ").where((w) => w.length > 2).toList();
    final scores = <int, int>{};

    _pagesText.forEach((page, text) {
      int score = 0;
      final lower = text.toLowerCase();
      for(final word in words){
        if(lower.contains(word)){
          score++;
        }
      }
      scores[page] = score;
    });

    final rankedPages = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final selectedPages = rankedPages.take(3).map((entry) => entry.key).toList();
    final bestPage = selectedPages.isNotEmpty ? selectedPages.first : widget.currentPage;
    final context = selectedPages
        .map((page) => '--- PAGE $page ---\n${_pagesText[page] ?? ""}')
        .join('\n\n');

    final service = GeminiService(_apiKey);

    return await service.askAI(
      question: _verbose ? """
Réponds en français.

Structure :

1. Résumé
2. Explication détaillée
3. Référence aux pages
4. Conseils pratiques

Question :

$question
""" : question,
      context: context,
      page: bestPage,
    );
  }

  // =====================================================
  // RECHERCHE HORS-LIGNE
  // =====================================================
  String _searchOffline(String question){
    final words = question.toLowerCase().split(" ").where((e) => e.trim().length > 2).toList();
    if(words.isEmpty){
      return "Je n'ai pas compris votre question.";
    }

    String bestText = "";
    int bestScore = 0;
    int bestPage = widget.currentPage;

    _pagesText.forEach((page, text) {
      int score = 0;
      final lower = text.toLowerCase();
      for(final word in words){
        if(lower.contains(word)){
          score++;
        }
      }
      if(score > bestScore){
        bestScore = score;
        bestText = text;
        bestPage = page;
      }
    });

    if(bestScore == 0){
      return """
❌ Aucun passage trouvé.

Essayez avec des mots-clés différents
ou activez Gemini.
""";
    }

    final excerpt = bestText.length > 3500 ? bestText.substring(0, 3500) : bestText;
    return """
📄 Source : Page $bestPage

${excerpt.trim()}
""";
  }

  // =====================================================
  // RESUME HORS-LIGNE
  // =====================================================
  String _summarizeOffline(){
    final sentences = _pdfText.split(RegExp(r'(?<=[.!?])\s+'));
    final results = <String>[];
    final keywords = ["objectif", "méthode", "résultat", "conclusion", "analyse", "important"];

    for(final sentence in sentences){
      final clean = sentence.trim().replaceAll("\n", " ");
      if(clean.length < 40) continue;

      final lower = clean.toLowerCase();
      if(keywords.any((k) => lower.contains(k))){
        results.add(clean);
      }
      if(results.length >= 5) break;
    }

    if(results.isEmpty){
      return "Impossible de générer un résumé local.";
    }

    return """
📝 Résumé automatique

${results.map((e) => "• $e").join("\n\n")}
""";
  }

  // =====================================================
  // EXTRACTION POINTS CLES
  // =====================================================
  String _extractKeyPointsOffline(){
    final sentences = _pdfText.split(RegExp(r'(?<=[.!?])\s+'));
    final points = <String>[];

    for(final sentence in sentences){
      final clean = sentence.trim().replaceAll("\n", " ");
      if(clean.length < 50 || clean.length > 250) continue;

      if(RegExp(r'\d+%|important|principal|objectif|résultat', caseSensitive: false).hasMatch(clean)){
        points.add(clean);
      }
      if(points.length >= 6) break;
    }

    if(points.isEmpty){
      return "Aucun point clé trouvé.";
    }

    return """
🔍 Points clés détectés

${points.map((e) => "• $e").join("\n\n")}
""";
  }

  // =====================================================
  // CONTINUER REPONSE
  // =====================================================
  Future<void> _continueAnswer() async {
    final index = _messages.lastIndexWhere((m) => m["role"] == "ai");
    if(index == -1) return;

    final previous = _messages[index]["text"] ?? "";

    setState(() {
      _loading = true;
    });

    try {
      String continuation;
      if(_online){
        final service = GeminiService(_apiKey);
        continuation = await service.continuePrevious(
          previous,
          context: _pdfText,
          maxContinuations: 1,
        );
      } else {
        continuation = """
Suite disponible uniquement
avec le mode Gemini.
""";
      }

      if (!mounted) return;
      setState(() {
        _messages[index]["text"] = """
$previous

$continuation
""";
      });

    } finally {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
    }
  }

  // =====================================================
  // OUTILS PDF
  // =====================================================
  int _safePageNumber(){
    try {
      return widget.viewerController.pageNumber;
    } catch(_) {
      return widget.currentPage;
    }
  }

  int _safePageCount(){
    try {
      return widget.viewerController.pageCount;
    } catch(_) {
      return _pagesText.length;
    }
  }

  void _safeJumpToPage(int page){
    try {
      widget.viewerController.jumpToPage(page);
    } catch(_){}
  }

  String _stripStars(String text){
    return text.replaceAll("*", "");
  }

  bool _lastAIIsTruncated(){
    for(int i = _messages.length - 1; i >= 0; i--){
      if(_messages[i]["role"] == "ai"){
        final text = _messages[i]["text"] ?? "";
        return text.endsWith("...");
      }
    }
    return false;
  }

  void _showWarningMessage(String text){
    setState(() {
      _messages.add({
        "role": "ai",
        "text": text
      });
    });
    _scrollBottom();
  }

  // =====================================================
  // INTERFACE UTILISATEUR
  // =====================================================
  @override
  Widget build(BuildContext context) {
    // Utilisation complète du thème de l'application
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // =====================================================
            // HEADER
            // =====================================================
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.cardColor,
                boxShadow: [
                  BoxShadow(
                    // Remplacement de Colors.black par shadowColor du thème
                    color: theme.shadowColor.withValues(alpha: 0.05),
                    blurRadius: 8,
                  )
                ]
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    // Utilisation des couleurs primaires du thème
                    backgroundColor: colorScheme.primaryContainer,
                    foregroundColor: colorScheme.onPrimaryContainer,
                    child: const Icon(Icons.smart_toy),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Assistant IA PDF",
                          // Utilisation du TextTheme
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.onSurface,
                          ) ?? const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          _online ? "🟢 Gemini connecté" : "🟠 Mode hors-ligne",
                          // Utilisation du TextTheme
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ) ?? const TextStyle(fontSize: 13),
                        )
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: colorScheme.onSurface),
                    onPressed: (){
                      Navigator.pop(context);
                    },
                  )
                ],
              ),
            ),

            // =====================================================
            // ACTIONS RAPIDES
            // =====================================================
            if(!_loading)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Row(
                    children: [
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: Icon(Icons.summarize, size: 18, color: colorScheme.primary),
                        label: const Text("Résumé"),
                        backgroundColor: colorScheme.surface,
                        side: BorderSide(color: colorScheme.outlineVariant),
                        onPressed: (){
                          setState(() {
                            _messages.add({
                              "role": "user",
                              "text": "Résumé du document"
                            });
                            _messages.add({
                              "role": "ai",
                              "text": _summarizeOffline()
                            });
                          });
                          _scrollBottom();
                        },
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: Icon(Icons.key, size: 18, color: colorScheme.secondary),
                        label: const Text("Points clés"),
                        backgroundColor: colorScheme.surface,
                        side: BorderSide(color: colorScheme.outlineVariant),
                        onPressed: (){
                          setState(() {
                            _messages.add({
                              "role": "ai",
                              "text": _extractKeyPointsOffline()
                            });
                          });
                          _scrollBottom();
                        },
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: Icon(
                          _isSpeaking ? (_isPaused ? Icons.play_arrow : Icons.pause) : Icons.volume_up,
                          size: 18,
                          color: colorScheme.tertiary,
                        ),
                        label: Text(!_isSpeaking ? "Lire page" : _isPaused ? "Reprendre" : "Pause"),
                        backgroundColor: colorScheme.surface,
                        side: BorderSide(color: colorScheme.outlineVariant),
                        onPressed: (){
                          if(!_isSpeaking){
                            _readCurrentPage();
                          } else if(_isPaused){
                            _resumeReading();
                          } else {
                            _pauseReading();
                          }
                        },
                      ),
                      if(_isSpeaking) ...[
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: Icon(Icons.stop, size: 18, color: colorScheme.error),
                          label: const Text("Stop"),
                          backgroundColor: colorScheme.surface,
                          side: BorderSide(color: colorScheme.outlineVariant),
                          onPressed: _stopReading,
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // =====================================================
            // MESSAGES
            // =====================================================
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(12),
                itemCount: _messages.length,
                itemBuilder: (context, index){
                  final msg = _messages[index];
                  // ChatBubble gère sûrement déjà son propre thème via Material,
                  // on s'assure juste de bien lui passer les données
                  return ChatBubble(
                    message: msg["text"] ?? "",
                    isUser: msg["role"] == "user",
                  );
                },
              ),
            ),

            // =====================================================
            // PROGRESSION EXTRACTION
            // =====================================================
            if(_loading)
              Container(
                padding: const EdgeInsets.all(10),
                color: theme.scaffoldBackgroundColor,
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colorScheme.primary, // Couleur du thème
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _currentExtractedPage > 0
                        ? "Analyse PDF : $_currentExtractedPage / $_totalPages pages"
                        : "Analyse du document...",
                        style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurface),
                      ),
                    )
                  ],
                ),
              ),

            // =====================================================
            // CONTINUER REPONSE
            // =====================================================
            if(!_loading && _lastAIIsTruncated())
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    icon: Icon(Icons.add, color: colorScheme.primary),
                    label: Text("Continuer", style: TextStyle(color: colorScheme.primary)),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: colorScheme.primary),
                    ),
                    onPressed: _continueAnswer,
                  ),
                ),
              ),

            // =====================================================
            // CHAMP MESSAGE
            // =====================================================
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.cardColor,
                border: Border(
                  top: BorderSide(
                    color: theme.dividerColor // Utilisation du dividerColor
                  )
                )
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !_loading,
                      maxLines: 5,
                      minLines: 1,
                      style: textTheme.bodyLarge?.copyWith(color: colorScheme.onSurface),
                      decoration: InputDecoration(
                        hintText: "Posez une question sur ce PDF...",
                        hintStyle: textTheme.bodyLarge?.copyWith(color: colorScheme.onSurfaceVariant),
                        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
                        ),
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: _loading ? colorScheme.surfaceContainerHighest : colorScheme.primary,
                    foregroundColor: _loading ? colorScheme.onSurfaceVariant : colorScheme.onPrimary,
                    child: IconButton(
                      icon: const Icon(Icons.send),
                      onPressed: _loading
                        ? null
                        : (){
                            _sendMessage(_controller.text);
                          },
                    ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

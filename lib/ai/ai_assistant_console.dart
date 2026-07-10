import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sync_pdf;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'widgets/chat_bubble.dart';
import 'services/gemini_service.dart';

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

class _AIAssistantConsoleState extends State<AIAssistantConsole> {
  // Clé API Gemini chargée depuis le fichier .env
  static final String _apiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

  final List<Map<String, String>> _messages = [];
  final TextEditingController _controller = TextEditingController();

  bool _loading = true;
  bool _online = false;
  // Force des réponses longues et structurées (utile si l'utilisateur veut des synthèses complètes)
  final bool _forceVerboseResponses = true;
  bool _autoContinuationAttempted = false;
  String _pdfText = "";
  final Map<int, String> _pagesText = {};

  @override
  void initState() {
    super.initState();
    _initializeAssistant();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _initializeAssistant() async {
    try {
      // Vérifier la connexion internet au démarrage
      final connection = await Connectivity().checkConnectivity();
      
      setState(() {
        _online = !connection.contains(ConnectivityResult.none) && 
                  _apiKey != "VOTRE_CLE_API_GEMINI" && 
                  _apiKey.isNotEmpty;
      });

      // Extraction de l'intégralité du texte du document PDF
      await _extractPdfText();

      setState(() {
        _loading = false;
        _messages.add({
          "role": "ai",
          "text": "Bonjour 👋\n\n"
              "Votre document est analysé.\n"
              "Vous pouvez me poser une question sur ce PDF."
        });
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _messages.add({
          "role": "ai",
          "text": "Erreur pendant l'analyse du document :\n$e"
        });
      });
    }
  }

  Future<void> _extractPdfText() async {
    final bytes = await File(widget.pdfPath).readAsBytes();
    final document = sync_pdf.PdfDocument(inputBytes: bytes);
    final extractor = sync_pdf.PdfTextExtractor(document);

    String completeText = "";

    for (int page = 0; page < document.pages.count; page++) {
      final text = extractor.extractText(
        startPageIndex: page,
        endPageIndex: page,
      );
      _pagesText[page + 1] = text;
      completeText += "\n\n--- PAGE ${page + 1} ---\n$text";
    }

    _pdfText = completeText;
    document.dispose();
  }

  /// Tente de comprendre et de traiter des questions spécifiques sur le document,
  /// la navigation, ou l'état physique du fichier sans forcément appeler l'IA externe.
  Future<String?> _handleSpecialIntents(String question) async {
    final cleanQuery = question.toLowerCase().trim();

    // 1. Intent: Salutations
    if (RegExp(r'\b(bonjour|salut|hello|hey|bonsoir|coucou|hi)\b').hasMatch(cleanQuery)) {
      return "Bonjour ! 👋 Comment puis-je vous aider aujourd'hui dans l'analyse de votre document ?";
    }

    // 2. Intent: Qui es-tu
    if (RegExp(r'\b(qui\s+es-tu|qui\s+est-tu|tu\s+es\s+qui|présente-toi|ton\s+nom|qui\s+vous\s+êtes)\b').hasMatch(cleanQuery)) {
      return "Je suis votre Assistant IA PDF intelligent. 🤖\n\n"
          "Je peux :\n"
          "• Répondre à vos questions sur le texte.\n"
          "• Piloter le lecteur pour vous amener à la page demandée.\n"
          "• Analyser la taille, le format et la structure du document.\n"
          "• Travailler en ligne (avec Gemini) ou localement (sans connexion !).";
    }

    // 3. Intent: Avis sur le document (Comment tu le trouves)
    // Résolution de l'erreur d'apostrophe via l'utilisation de guillemets doubles pour la chaîne brute
    if (RegExp(r"(comment\s+tu\s+trouves|ton\s+avis|qu'en\s+penses-tu|que\s+penses-tu|critique\s+ce\s+document)").hasMatch(cleanQuery)) {
      final pageCount = _pagesText.length;
      final wordCount = _pdfText.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
      
      String density = "léger";
      if (wordCount > 5000) {
        density = "très dense et technique";
      } else if (wordCount > 1500) density = "modérément structuré";

      return "📊 Voici mon analyse globale de ce document :\n\n"
          "• Il comporte $pageCount pages pour environ $wordCount mots.\n"
          "• C'est un document $density.\n\n"
          "Le style général est plutôt professionnel. Vous pouvez cliquer sur le bouton 'Résumer' ci-dessus pour obtenir une synthèse complète de son message principal !";
    }

    // 4. Intent: Poids/Taille du document
    if (RegExp(r'(pèse|poids|taille|lourd|octets|mo|ko|mb|kb|size)').hasMatch(cleanQuery)) {
      try {
        final file = File(widget.pdfPath);
        final bytes = file.lengthSync();
        final kb = bytes / 1024;
        final mb = kb / 1024;
        final finalSize = mb >= 1.0 
            ? "${mb.toStringAsFixed(2)} Mo" 
            : "${kb.toStringAsFixed(1)} Ko";

        return "📁 Informations sur le fichier :\n\n"
            "• Poids sur le disque : $finalSize\n"
            "• Nombre total de pages : ${_pagesText.length} pages.\n"
            "• Statut d'extraction : ${_pdfText.trim().isEmpty ? 'Vide/Scan uniquement' : 'Texte disponible'}";
      } catch (e) {
        return "Je ne parviens pas à accéder aux informations physiques du fichier : $e";
      }
    }

    // 5. Intent: Navigation de page ("va à la page X", "que dit la page X")
    // Intent: Préparer soutenance / défense (détection plus large)
    final defenseKeywords = [
      'defense', 'défense', 'soutenance', 'préparer', 'préparation', 'présentation', 'presentation',
      'soutenir', 'defend', 'defence', 'focus', 'focaliser', 'concentrer', 'sur quoi', 'que dois',
      'plan de soutenance', 'slides', 'diapos', 'diapositives', 'questions', 'piège', 'pièges',
      'what to focus', 'how to prepare', 'prepare my defense', 'prepare my defence'
    ];

    if (defenseKeywords.any((k) => cleanQuery.contains(k))) {
      try {
        return await _prepareDefenseFocus();
      } catch (e) {
        debugPrint('Erreur préparation défense: $e');
        return 'Je peux vous aider à préparer la soutenance, mais une erreur est survenue lors de l\'analyse du document.';
      }
    }
    // Navigation spéciale : première / dernière / suivante / précédente
    if (RegExp(r'\b(first|start|beginning|premi[èe]re|premier|au d[eé]but|debut|go to start)\b', caseSensitive: false).hasMatch(cleanQuery)) {
      try {
        widget.viewerController.jumpToPage(1);
      } catch (e) {
        debugPrint("Impossible d'aller à la première page : $e");
      }
      final cur = widget.viewerController.pageNumber > 0 ? widget.viewerController.pageNumber : 1;
      return "📖 Déplacé à la première page (Page $cur).";
    }

    if (RegExp(r'\b(last|end|fin|dernier|derni[eè]re|la fin|go to end)\b', caseSensitive: false).hasMatch(cleanQuery)) {
      try {
        final total = widget.viewerController.pageCount > 0 ? widget.viewerController.pageCount : _pagesText.length;
        widget.viewerController.jumpToPage(total);
      } catch (e) {
        debugPrint("Impossible d'aller à la dernière page : $e");
      }
      final cur = widget.viewerController.pageNumber > 0 ? widget.viewerController.pageNumber : _pagesText.length;
      return "📖 Déplacé à la dernière page (Page $cur).";
    }

    if (RegExp(r'\b(next|suivante|suivant|page suivante|page suivante|page\s+suivante)\b', caseSensitive: false).hasMatch(cleanQuery)) {
      try {
        widget.viewerController.nextPage();
      } catch (e) {
        debugPrint("Impossible d'aller à la page suivante : $e");
      }
      final cur = widget.viewerController.pageNumber > 0 ? widget.viewerController.pageNumber : widget.currentPage;
      return "📖 Page suivante affichée (Page $cur).";
    }

    if (RegExp(r'\b(previous|prev|pr[ée]c[ée]dente|pr[ée]c[ée]dent|page pr[ée]c[ée]dente|page précédente)\b', caseSensitive: false).hasMatch(cleanQuery)) {
      try {
        widget.viewerController.previousPage();
      } catch (e) {
        debugPrint("Impossible d'aller à la page précédente : $e");
      }
      final cur = widget.viewerController.pageNumber > 0 ? widget.viewerController.pageNumber : widget.currentPage;
      return "📖 Page précédente affichée (Page $cur).";
    }

    final pageMatch = RegExp(r'(?:page|p\.)\s*(\d+)').firstMatch(cleanQuery);
    if (pageMatch != null) {
      final targetPageNum = int.tryParse(pageMatch.group(1) ?? '');
      if (targetPageNum != null) {
        final totalPages = _pagesText.length;
        if (targetPageNum < 1 || targetPageNum > totalPages) {
          return "La page $targetPageNum n'existe pas. Ce document ne contient que $totalPages pages.";
        }

        // Action de défilement physique sur le visualiseur !
        try {
          widget.viewerController.jumpToPage(targetPageNum);
        } catch (e) {
          debugPrint("Impossible de faire défiler automatiquement : $e");
        }

        final pageText = _pagesText[targetPageNum] ?? "";
        final cleanText = pageText.trim();
        final preview = cleanText.length > 350 
            ? "${cleanText.substring(0, 350)}..." 
            : cleanText;

        return "📖 Page $targetPageNum (Affichée à l'écran) :\n\n"
            "${preview.isNotEmpty ? '"$preview"' : '_Cette page semble vide ou ne contient que des images._'}";
      }
    }

    // 6. Intent: Le document est-il numéroté ?
    if (RegExp(r'(numéroté|numéroter|pagination|numéro\s+de\s+page|numéros\s+de\s+page)').hasMatch(cleanQuery)) {
      int scoreNumerotation = 0;
      // Analyse heuristique rapide des 10 premières pages
      _pagesText.forEach((page, text) {
        if (page > 10) return;
        final lowerText = text.toLowerCase();
        // Cherche le numéro de page isolé ou un format "X / Y"
        if (lowerText.contains(RegExp('\\b$page\\b')) || lowerText.contains('page $page')) {
          scoreNumerotation++;
        }
      });

      final bool isNumbered = scoreNumerotation >= (_pagesText.length > 10 ? 5 : _pagesText.length / 2);

      if (isNumbered) {
        return "🔍 Analyse de pagination :\n\n"
            "Oui, le document semble correctement numéroté.\n"
            "J'ai détecté des mentions claires de numéros de pages correspondant à la structure réelle du document lors de l'extraction textuelle.";
      } else {
        return "🔍 Analyse de pagination :\n\n"
            "La numérotation textuelle est faible ou invisible.\n"
            "Il se peut que les numéros soient intégrés dans des images non-indexées ou que le document ne comporte aucun indicateur visuel de pagination brute.";
      }
    }

    return null; // Aucun raccourci matché, on passe à l'IA ou à la recherche classique
  }

  Future<void> _sendMessage(String question) async {
    if (question.trim().isEmpty) return;

    setState(() {
      _messages.add({
        "role": "user",
        "text": question,
      });
      _loading = true;
    });

    _controller.clear();

    try {
      String answer;

      // Étape 1 : Vérification des questions spécifiques (Intents)
      final specialResponse = await _handleSpecialIntents(question);
      
      if (specialResponse != null) {
        answer = specialResponse;
      } else {
        if (_online) {
          try {
            answer = await _askGemini(question);
          } catch (networkError) {
            debugPrint("Erreur réseau Gemini détectée : $networkError");
            setState(() => _online = false); // On bascule de force en hors-ligne
            answer = "🌐 Impossible de joindre l'IA (problème réseau). Basculement en mode local :\n\n${_searchOffline(question)}";
          }
        } else {
          answer = _searchOffline(question);
        }
      }

      answer = _stripStars(answer);
      setState(() {
        _messages.add({
          "role": "ai",
          "text": answer,
        });
      });

      if (_online && !_autoContinuationAttempted && _isTextTruncated(answer)) {
        _autoContinuationAttempted = true;
        final lastIndex = _messages.lastIndexWhere((m) => m['role'] == 'ai');
        if (lastIndex != -1) {
          final lastText = _messages[lastIndex]['text'] ?? '';
          try {
            final service = GeminiService(_apiKey);
            final continuation = await service.continuePrevious(lastText, context: _pdfText, maxContinuations: 1);
            if (continuation.trim().isNotEmpty) {
              setState(() {
                _messages[lastIndex]['text'] = '${lastText.trim()}\n\n${continuation.trim()}';
              });
            }
          } catch (e) {
            debugPrint('Erreur relance automatique continuation : $e');
          }
        }
      }
    } catch (e) {
      setState(() {
        _messages.add({
          "role": "ai",
          "text": "Une erreur est survenue : $e",
        });
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<String> _prepareDefenseFocus() async {
    // Si en ligne, demander à Gemini une synthèse spécialisée pour la soutenance
    if (_online) {
      try {
        final service = GeminiService(_apiKey);
        final resp = await service.prepareDefense(document: _pdfText);
        if (resp.trim().isNotEmpty) return resp;
      } catch (e) {
        debugPrint('Préparation soutenance en ligne échouée : $e');
        // fallback vers analyse hors-ligne
      }
    }

    // Analyse basique hors-ligne pour extraire objectifs, contributions, méthodes, résultats, limites
    final text = _pdfText.replaceAll('\r', '');

    String excerpt(int maxChars) {
      final clean = text.trim();
      return clean.isEmpty ? '' : (clean.length <= maxChars ? clean : '${clean.substring(0, maxChars)}...');
    }

    String findFirstMatch(List<RegExp> patterns, {int maxLen = 300}) {
      for (final p in patterns) {
        final m = p.firstMatch(text);
        if (m != null) {
          final start = (m.start - 120).clamp(0, text.length);
          final end = (m.end + 240).clamp(0, text.length);
          final s = text.substring(start, end).replaceAll('\n', ' ').trim();
          return s.length <= maxLen ? s : '${s.substring(0, maxLen)}...';
        }
      }
      return '';
    }

    final obj = findFirstMatch([RegExp(r'\b(objectif|but|objectif principal|objectifs)\b', caseSensitive: false)]);
    final contrib = findFirstMatch([RegExp(r'\b(contribu|apport|novateur|nouveau|original)\b', caseSensitive: false)]);
    final method = findFirstMatch([RegExp(r'\b(m[ée]thodolog|m[ée]thode|protocole|exp[ée]riment)\b', caseSensitive: false)]);
    final results = findFirstMatch([RegExp(r'\b(r[eé]sultat|conclusion|perform|pr[eé]cision|accuracy|f1|taux)\b', caseSensitive: false)]);
    final limits = findFirstMatch([RegExp(r'\b(limit|limitation|biais|faible|probl[eè]me|probl[èe]me)\b', caseSensitive: false)]);

    final titleOrAbstract = excerpt(600);

    final buffer = StringBuffer();
    buffer.writeln("Synthèse pour la soutenance :\n");

    // Objectif
    buffer.writeln("OBJECTIF — En une phrase :");
    if (obj.isNotEmpty) {
      buffer.writeln("$obj\n");
    } else {
      buffer.writeln("(Information non trouvée) — Résumez en une phrase l'objectif principal du mémoire.\n");
    }

    // Contributions
    buffer.writeln("PRINCIPALES CONTRIBUTIONS :");
    if (contrib.isNotEmpty) {
      buffer.writeln("- ${contrib.replaceAll('\n', ' ').trim()}\n");
    } else {
      buffer.writeln("- (À expliciter) Identifiez 2–3 apports concrets : méthode, application, résultats.\n");
    }

    // Méthode
    buffer.writeln("MÉTHODOLOGIE (3–4 lignes) :");
    if (method.isNotEmpty) {
      buffer.writeln("${method.replaceAll('\n', ' ').trim()}\n");
    } else {
      buffer.writeln("Expliquez brièvement le protocole, les données utilisées et les choix évalués.\n");
    }

    // Résultats
    buffer.writeln("RÉSULTATS CLÉS À METTRE EN AVANT :");
    if (results.isNotEmpty) {
      buffer.writeln("- ${results.replaceAll('\n', ' ').trim()}\n");
    } else {
      buffer.writeln("- (Sélectionnez 2–3 résultats mesurables : chiffres, comparaisons, effets.)\n");
    }

    // Limites
    buffer.writeln("LIMITES & RÉPONSES PRÉPARÉES :");
    if (limits.isNotEmpty) {
      buffer.writeln("- ${limits.replaceAll('\n', ' ').trim()}\n");
    } else {
      buffer.writeln("- (Préparez 2 limites et une réponse concise pour chacune.)\n");
    }

    // Slides recommandées
    buffer.writeln("PLAN DE DIAPOSITIVES SUGGÉRÉ (6–8) :");
    buffer.writeln("1. Titre + contexte — phrase d'accroche\n2. Problème & motivation — pourquoi ça compte\n3. Objectifs & contributions — 1 phrase chacune\n4. Méthodologie — schéma/points clés\n5. Résultats (1) — graphique + interprétation\n6. Résultats (2) — comparaison / robustesse\n7. Discussion & limites — réponses préparées\n8. Conclusion & perspectives — rappel contribution\n");

    buffer.writeln("SCRIPT ORAL (une phrase par diapo) :\n- Préparez 6–8 phrases de 10–20 mots pour guider votre présentation et conclure sur l'apport.\n");

    // Extrait utile
    if (titleOrAbstract.isNotEmpty) {
      buffer.writeln("EXTRAIT UTILE (début/abstract) :\n$titleOrAbstract\n");
    }

    buffer.writeln("QUESTIONS PROBABLES (exemples) :\n- Préparez des réponses courtes pour les questions sur la méthode, la robustesse, les limites et la reproductibilité.");

    return buffer.toString();
  }

  Future<String> _askGemini(String question) async {
    // 1. Recherche intelligente du meilleur contexte de page
    int bestPage = widget.currentPage;
    String bestText = _pagesText[widget.currentPage] ?? "";
    int bestScore = 0;

    final words = question.toLowerCase().split(" ").where((e) => e.trim().isNotEmpty).toList();
    _pagesText.forEach((page, text) {
      int score = 0;
      final lower = text.toLowerCase();
      for (final word in words) {
        if (lower.contains(word)) {
          score++;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestText = text;
        bestPage = page;
      }
    });

    // Si aucun mot-clé ne correspond, on utilise par défaut la page actuellement lue
    if (bestScore == 0) {
      bestPage = widget.currentPage;
      bestText = _pagesText[widget.currentPage] ?? "";
    }

    // 2. Appel au service d'IA
    final geminiService = GeminiService(_apiKey);
    String finalQuestion = question;
    if (_forceVerboseResponses) {
      finalQuestion = "En français, fournis une réponse détaillée et structurée en sections :\n" 
          "1) Résumé concis, 2) Détails pertinents (références aux pages si possible), 3) Implications/pratiques, 4) Conseils pour la présentation.\n" 
          "Reste factuel et utilise le contexte fourni du document.\n\nQuestion : $question";
    }

    return await geminiService.askAI(
      question: finalQuestion,
      context: bestText,
      page: bestPage,
    );
  }

  String _expandOfflineAnswer(String shortExerpt, int page, String question) {
    final buffer = StringBuffer();
    buffer.writeln("RÉPONSE DÉTAILLÉE (Mode Hors-ligne) :\n");
    if (shortExerpt.trim().isNotEmpty) {
      buffer.writeln("Extrait source (Page $page) :\n$shortExerpt\n");
    }

    buffer.writeln("1) Résumé concis :");
    buffer.writeln("- Résumez le passage ci‑dessus en 1–2 phrases claires.");

    buffer.writeln("\n2) Détails et contexte :");
    buffer.writeln("- Expliquez brièvement les éléments techniques, méthodes et résultats évoqués.");

    buffer.writeln("\n3) Implications pratiques :");
    buffer.writeln("- Que signifie ce passage pour l'application, la robustesse, ou la généralisation ?");

    buffer.writeln("\n4) Conseils pour la soutenance :");
    buffer.writeln("- Points à mettre en avant, éléments visuels recommandés, et réponses aux questions probables.");

    buffer.writeln("\n💡 Astuce : activez le mode en ligne pour obtenir une synthèse complète basée sur l'ensemble du document.");
    return buffer.toString();
  }

  String _stripStars(String text) {
    return text.replaceAll('*', '');
  }

  String _searchOffline(String question) {
    final words = question.toLowerCase().split(" ").where((e) => e.trim().length > 2).toList();
    if (words.isEmpty) {
      return "Je n'ai pas compris votre question. Essayez d'utiliser des mots-clés plus précis.";
    }

    String bestParagraph = "";
    int bestScore = 0;
    int bestPage = widget.currentPage;

    // Découpage du texte complet en paragraphes
    final paragraphs = _pdfText.split(RegExp(r'\n\s*\n'));

    for (var para in paragraphs) {
      if (para.trim().isEmpty) continue;

      // Détection de la page associée à ce paragraphe
      int pageNum = widget.currentPage;
      final pageMatch = RegExp(r'--- PAGE (\d+) ---').firstMatch(para);
      if (pageMatch != null) {
        pageNum = int.tryParse(pageMatch.group(1) ?? '') ?? widget.currentPage;
      }

      int score = 0;
      final lowerPara = para.toLowerCase();
      for (final word in words) {
        if (lowerPara.contains(word)) {
          score += 1;
        }
      }

      if (score > bestScore) {
        bestScore = score;
        bestParagraph = para;
        bestPage = pageNum;
      }
    }

    if (bestScore == 0) {
      return "Je n'ai pas trouvé de paragraphe contenant ces mots-clés en mode hors-ligne.\n\n"
          "💡 Conseil : Activez votre connexion Internet pour laisser Gemini 1.5 interpréter votre phrase de manière créative !";
    }

    // Nettoyer les balises internes du paragraphe pour l'affichage
    final cleanedParagraph = bestParagraph
        .replaceAll(RegExp(r'--- PAGE \d+ ---'), '')
        .trim();

    if (_forceVerboseResponses) {
      return _expandOfflineAnswer(cleanedParagraph, bestPage, question);
    }

    return "📄 Source : Page $bestPage (Analyse locale hors-ligne)\n\n"
      "Voici l'extrait le plus pertinent trouvé :\n"
      "\"$cleanedParagraph\"";
  }

  String _summarizeOffline() {
    final sentences = _pdfText.split(RegExp(r'(?<=[.!?])\s+'));
    final summaryPoints = <String>[];

    final summaryKeywords = [
      'résumé', 'conclure', 'conclusion', 'introduction', 
      'important', 'but', 'objectif', 'principal', 'synthèse'
    ];

    for (var sentence in sentences) {
      final clean = sentence.trim().replaceAll('\n', ' ');
      if (clean.length < 30 || clean.length > 200) continue;

      final lower = clean.toLowerCase();
      bool matches = false;
      for (var keyword in summaryKeywords) {
        if (lower.contains(keyword)) {
          matches = true;
          break;
        }
      }

      if (matches && !summaryPoints.contains(clean)) {
        summaryPoints.add(clean);
      }

      if (summaryPoints.length >= 5) break;
    }

    // Si aucune phrase clé n'est trouvée, on prend le début de chaque page
    if (summaryPoints.isEmpty) {
      _pagesText.forEach((page, text) {
        if (summaryPoints.length < 4) {
          final firstSentence = text.split(RegExp(r'(?<=[.!?])\s+'))
              .firstWhere((s) => s.trim().length > 30, orElse: () => '');
          if (firstSentence.isNotEmpty) {
            summaryPoints.add("Page $page : ${firstSentence.trim().replaceAll('\n', ' ')}");
          }
        }
      });
    }

    return "📝 Résumé automatique du document (Mode Hors-ligne)\n\n${summaryPoints.map((p) => "• $p").join("\n\n")}";
  }

  bool _isTextTruncated(String text) {
    final t = text.trim();
    if (t.isEmpty) return false;
    if (t.endsWith('...')) return true;
    return !RegExp(r'[.!?]$').hasMatch(t);
  }

  bool _lastAIIsTruncated() {
    for (int i = _messages.length - 1; i >= 0; i--) {
      final m = _messages[i];
      if (m['role'] == 'ai') {
        final t = (m['text'] ?? '').trim();
        return _isTextTruncated(t);
      }
    }
    return false;
  }

  Future<void> _continueAnswer() async {
    final lastIndex = _messages.lastIndexWhere((m) => m['role'] == 'ai');
    if (lastIndex == -1) return;
    final lastText = _messages[lastIndex]['text'] ?? '';

    setState(() {
      _loading = true;
    });

    try {
      String continuation;
      if (_online) {
        try {
          final service = GeminiService(_apiKey);
          continuation = await service.continuePrevious(lastText, context: _pdfText, maxContinuations: 2);
        } catch (e) {
          debugPrint('Erreur continuation en ligne: $e');
          setState(() => _online = false);
          continuation = _expandOfflineAnswer(lastText, widget.currentPage, 'Continuation hors-ligne');
        }
      } else {
        continuation = _expandOfflineAnswer(lastText, widget.currentPage, 'Continuation hors-ligne');
      }

      setState(() {
        // Concaténer la continuation à la dernière réponse AI
        _messages[lastIndex]['text'] = '${lastText.trim()}\n\n${continuation.trim()}';
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  String _extractKeyPointsOffline() {
    final sentences = _pdfText.split(RegExp(r'(?<=[.!?])\s+'));
    final keyPoints = <String>[];

    // Recherche de dates, pourcentages, valeurs monétaires ou termes définis
    final keyPatterns = [
      RegExp(r'\b(19|20)\d{2}\b'), // Années
      RegExp(r'\d+[\s]*%'),        // Pourcentages
      RegExp(r'\d+[\s]*(€|\$|CHF|dollars|euros)'), // Monnaies
      RegExp(r'(est défini par|signifie|consiste à|notamment|important)'), // Mots d'importance
    ];

    for (var sentence in sentences) {
      final clean = sentence.trim().replaceAll('\n', ' ');
      if (clean.length < 40 || clean.length > 180) continue;

      bool isImportant = false;
      for (var pattern in keyPatterns) {
        if (pattern.hasMatch(clean)) {
          isImportant = true;
          break;
        }
      }

      if (isImportant && !keyPoints.contains(clean)) {
        keyPoints.add(clean);
      }

      if (keyPoints.length >= 6) break;
    }

    if (keyPoints.isEmpty) {
      return "Aucun point clé (dates, chiffres ou définitions explicites) n'a pu être extrait automatiquement hors-ligne.\n\n"
          "💡 Astuce : Passez en ligne pour que l'IA Gemini lise et comprenne le sens profond du document.";
    }

    return "🔍 Points clés détectés (Mode Hors-ligne) :\n\n${keyPoints.map((kp) => "• $kp").join("\n\n")}";
  }

  Future<void> _handleSummarize() async {
    setState(() {
      _messages.add({"role": "user", "text": "Peux-tu me faire un résumé du document ?"});
      _loading = true;
    });

    try {
      String result;
      if (_online) {
        try {
          final service = GeminiService(_apiKey);
          result = await service.summarize(document: _pdfText);
        } catch (networkError) {
          debugPrint("Erreur réseau Gemini : $networkError");
          setState(() => _online = false);
          result = "🌐 Connexion à Gemini perdue. Voici un résumé généré localement :\n\n${_summarizeOffline()}";
        }
      } else {
        result = _summarizeOffline();
      }
      setState(() {
        _messages.add({"role": "ai", "text": result});
      });
    } catch (e) {
      _showWarningMessage("Impossible de générer le résumé : $e");
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _handleExtractKeyPoints() async {
    setState(() {
      _messages.add({"role": "user", "text": "Extrais les points importants de ce document."});
      _loading = true;
    });

    try {
      String result;
      if (_online) {
        try {
          final service = GeminiService(_apiKey);
          result = await service.extractKeyPoints(document: _pdfText);
        } catch (networkError) {
          debugPrint("Erreur réseau Gemini : $networkError");
          setState(() => _online = false);
          result = "🌐 Connexion à Gemini perdue. Voici les points clés trouvés localement :\n\n${_extractKeyPointsOffline()}";
        }
      } else {
        result = _extractKeyPointsOffline();
      }
      setState(() {
        _messages.add({"role": "ai", "text": result});
      });
    } catch (e) {
      _showWarningMessage("Impossible d'extraire les points clés : $e");
    } finally {
      setState(() => _loading = false);
    }
  }

  

  void _showWarningMessage(String text) {
    setState(() {
      _messages.add({
        "role": "ai",
        "text": text,
      });
    });
  }

  String get _statusText {
    if (!_online) {
      if (_apiKey == "VOTRE_CLE_API_GEMINI" || _apiKey.isEmpty) {
        return "🟠 Clé API manquante (Analyse Hors-ligne)";
      }
      return "🟠 Hors-ligne (Traitement local)";
    }
    return "🟢 En ligne (Gemini 2.5 Flash)";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            // ===============================
            // HEADER
            // ===============================
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(color: Theme.of(context).shadowColor.withValues(alpha: 0.08), blurRadius: 10),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    height: 45,
                    width: 45,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xff2563EB), Color(0xff7C3AED)],
                      ),
                    ),
                    child: const Icon(Icons.smart_toy, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Assistant IA PDF",
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          _statusText,
                          style: TextStyle(fontSize: 13, color: Theme.of(context).textTheme.bodySmall?.color),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // ===============================
            // QUICK ACTION CHIPS
            // ===============================
            if (!_loading && _pdfText.isNotEmpty)
              Container(
                color: Theme.of(context).cardColor,
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.summarize, size: 16, color: Colors.blue),
                        label: Text(_online ? "Résumer via Gemini" : "Résumé local (Hors-ligne)"),
                        onPressed: _handleSummarize,
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(Icons.vpn_key, size: 16, color: Colors.purple),
                        label: Text(_online ? "Points clés via Gemini" : "Points clés locaux"),
                        onPressed: _handleExtractKeyPoints,
                      ),
                    ],
                  ),
                ),
              ),

            // ===============================
            // MESSAGES LIST
            // ===============================
            Expanded(
              child: _loading && _messages.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      padding: const EdgeInsets.only(top: 15, bottom: 10),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        return ChatBubble(
                          message: message["text"] ?? "",
                          isUser: message["role"] == "user",
                        );
                      },
                    ),
            ),

            // ===============================
            // BOUTON: Continuer la réponse si la dernière sortie IA semble tronquée
            // ===============================
            if (!_loading && _messages.isNotEmpty && _lastAIIsTruncated())
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.playlist_add),
                    label: const Text('Continuer la réponse'),
                    onPressed: _loading ? null : _continueAnswer,
                  ),
                ),
              ),

            // ===============================
            // IA LOADING INDICATOR
            // ===============================
            if (_loading)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      "Analyse du document en cours...",
                      style: TextStyle(color: Theme.of(context).textTheme.bodySmall?.color),
                    ),
                  ],
                ),
              ),

            // ===============================
            // ZONE QUESTION INPUT
            // ===============================
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      enabled: !_loading,
                      minLines: 1,
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: "Posez une question sur ce PDF...",
                        filled: true,
                        fillColor: Theme.of(context).inputDecorationTheme.fillColor ?? Theme.of(context).colorScheme.surfaceContainerHighest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                      ),
                      style: TextStyle(color: Theme.of(context).textTheme.bodyMedium?.color),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0xff2563EB),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.send, color: Colors.white),
                      onPressed: _loading ? null : () => _sendMessage(_controller.text),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
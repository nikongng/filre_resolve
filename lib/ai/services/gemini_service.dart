import 'dart:convert';

import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:http/http.dart' as http;

class GeminiService {
  final String apiKey;
  final String modelName;

  /// `modelName` is configurable so you can switch models without editing code.
  /// Default now set to Gemini 2.5 Flash which is available.
  GeminiService(this.apiKey, {this.modelName = 'gemini-2.5-flash'});

  // If a document is extremely long, trim it to a reasonable size to avoid token caps.
  String _prepareDocumentContext(String document, {int maxChars = 16000}) {
    final clean = document.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= maxChars) return clean;
    return '${clean.substring(0, maxChars)}\n\n[Document tronqué — activez le mode en ligne complet si besoin]';
  }

  // Helper to call model.generateContent and attempt automatic continuations
  // when the response appears truncated (ends without punctuation or ends with '...').
  Future<String> _generateWithContinuations(GenerativeModel model, List<Content> contents,
      {int maxContinuations = 2}) async {
    String aggregate = '';
    try {
      var response = await model.generateContent(contents);
      final text = response.text ?? '';
      aggregate = text;

          bool seemsTruncated(String s) {
            final trimmed = s.trim();
            if (trimmed.isEmpty) return false;
            if (trimmed.endsWith('...')) return true;
            // If the last visible character is not sentence-ending punctuation, consider truncated
            if (!RegExp(r'[.!?]$').hasMatch(trimmed)) return true;
            return false;
          }

      int attempts = 0;
      while (seemsTruncated(aggregate) && attempts < maxContinuations) {
        attempts++;
        // Ask the model to continue the previous answer succinctly.
        final contPrompt = Content.text(
            "Poursuis la réponse précédente en français, sans répéter le texte déjà fourni. Continue exactement là où tu t'es arrêté.");
        final contResp = await model.generateContent([contPrompt]);
        final contText = contResp.text ?? '';
        if (contText.trim().isEmpty) break;
        aggregate = '${aggregate.trimRight()}\n$contText';
      }

      return aggregate;
    } catch (e) {
      rethrow;
    }
  }

  /// Demande au modèle de poursuivre une réponse précédente.
  Future<String> continuePrevious(String previousText, {String? context, int maxContinuations = 2}) async {
    if (apiKey.isEmpty) throw Exception('Clé API manquante');

    final model = GenerativeModel(
      model: modelName,
      apiKey: apiKey,
      generationConfig: GenerationConfig(
        temperature: 0.2,
        maxOutputTokens: 1500,
      ),
    );

    final buffer = StringBuffer();
    if (context != null && context.isNotEmpty) {
      buffer.writeln('DOCUMENT :');
      buffer.writeln(_prepareDocumentContext(context));
      buffer.writeln('\n---\n');
    }
    buffer.writeln('RÉPONSE PRÉCÉDENTE :\n');
    buffer.writeln(previousText);
    buffer.writeln('\nINSTRUCTION : Poursuis cette réponse en français, sans répéter, et termine proprement la phrase.');

    final content = Content.text(buffer.toString());
    final text = await _generateWithContinuations(model, [content], maxContinuations: maxContinuations);
    return text;
  }

  /// Envoie une question à Gemini avec un contexte extrait du PDF
  ///
  /// context = passage trouvé dans le PDF
  /// page = numéro de page source
  /// question = question utilisateur
  Future<String> askAI({
    required String question,
    required String context,
    required int page,
  }) async {
    if (apiKey.isEmpty) {
      throw Exception("Clé API Gemini manquante");
    }

    final model = GenerativeModel(
      model: modelName,
      apiKey: apiKey,
      generationConfig: GenerationConfig(
        temperature: 0.3,
        maxOutputTokens: 1400,
      ),
    );

    final prompt = """
Tu es un assistant IA spécialisé dans l'analyse de documents PDF.
Réponds aux questions de l'utilisateur de la façon suivante :
- Si le document contient l'information, utilise-la.
- Si le document ne contient pas l'information, réponds à partir de ta connaissance générale.
- Ne demande pas de texte supplémentaire à l'utilisateur sauf si la question est trop vague.
- Indique toujours la source :
  • "Page X" si l'information est tirée du document,
  • "Source : information générale" si elle vient de connaissances générales.
- Réponds de manière claire, professionnelle et structurée.
- Utilise des listes si cela améliore la compréhension.

DOCUMENT :
${_prepareDocumentContext(context)}

QUESTION :
$question

Format de réponse attendu :
Réponse :
(votre réponse)

Source :
Page $page
""";

    try {
      final content = Content.text(prompt);
      final text = await _generateWithContinuations(model, [content], maxContinuations: 1);
      if (text.trim().isEmpty) return "Aucune réponse générée.\n\nSource : Page $page";
      return text;
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('not found') || msg.contains('is not found')) {
        throw Exception(
            "Erreur Gemini : le modèle '$modelName' est introuvable pour la version d'API utilisée. "
            "Vérifiez les modèles disponibles (ModelService.ListModels) ou choisissez un modèle supporté.");
      }
      throw Exception("Erreur Gemini : $e");
    }
  }

  /// Liste programmatique des modèles disponibles via l'API Generative Language.
  /// Retourne une liste d'objets contenant `name` et `supportedMethods` si disponibles.
  Future<List<Map<String, dynamic>>> listAvailableModels() async {
    if (apiKey.isEmpty) {
      throw Exception('Clé API Gemini manquante');
    }

    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models?key=$apiKey');

    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) {
        throw Exception('Impossible de lister les modèles : ${resp.statusCode} ${resp.body}');
      }

      final Map<String, dynamic> jsonResp = jsonDecode(resp.body) as Map<String, dynamic>;
      final List<dynamic>? models = jsonResp['models'] as List<dynamic>?;
      if (models == null) return [];

      final List<Map<String, dynamic>> result = [];
      for (final m in models) {
        if (m is Map<String, dynamic>) {
          result.add({
            'name': m['name'] ?? m['model'] ?? '',
            'supportedMethods': m['supportedMethods'] ?? m['supported_methods'] ?? [],
            'description': m['description'] ?? ''
          });
        }
      }

      return result;
    } catch (e) {
      throw Exception('Erreur lors de la récupération des modèles : $e');
    }
  }

  /// Fonction pour résumer un document
  Future<String> summarize({
    required String document,
  }) async {
    final model = GenerativeModel(
      model: modelName,
      apiKey: apiKey,
    );

    // prompt intentionally generated inline when calling the model

    try {
      final prompt = '''
Tu es un assistant IA spécialisé dans la synthèse de documents PDF.
Rédige une réponse en français, claire, structurée et concise.
N'utilise que les informations contenues dans le document fourni.

DOCUMENT :
${_prepareDocumentContext(document)}

RÉPONSE ATTENDUE :
Fournis un résumé pertinent du document en français.
''';
      final content = Content.text(prompt);
      final text = await _generateWithContinuations(model, [content], maxContinuations: 1);
      return text.isNotEmpty ? text : "Impossible de générer le résumé.";
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('not found') || msg.contains('is not found')) {
        return "Erreur Gemini : le modèle '$modelName' est introuvable. Vérifiez les modèles disponibles (ModelService.ListModels).";
      }
      return "Erreur Gemini : $e";
    }
  }

  /// Extraction des points importants
  Future<String> extractKeyPoints({
    required String document,
  }) async {
    final model = GenerativeModel(
      model: modelName,
      apiKey: apiKey,
    );

    // prompt intentionally generated inline when calling the model

    try {
      final prompt = '''
Tu es un assistant IA spécialisé dans l'analyse de documents PDF.
Rédige une réponse en français, claire et structurée.
Extrait les points clés importants du document fourni.

DOCUMENT :
${_prepareDocumentContext(document)}

RÉPONSE ATTENDUE :
Liste les points clés importants du document en français, avec une structure simple et concise.
''';
      final content = Content.text(prompt);
      final text = await _generateWithContinuations(model, [content], maxContinuations: 1);
      return text.isNotEmpty ? text : "Aucun point important trouvé.";
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('not found') || msg.contains('is not found')) {
        return "Erreur Gemini : le modèle '$modelName' est introuvable. Vérifiez les modèles disponibles (ModelService.ListModels).";
      }
      return "Erreur Gemini : $e";
    }
  }

  /// Prépare des recommandations pour une soutenance/défense à partir du document
  Future<String> prepareDefense({
    required String document,
  }) async {
    final model = GenerativeModel(
      model: modelName,
      apiKey: apiKey,
      generationConfig: GenerationConfig(
        temperature: 0.2,
        maxOutputTokens: 3000,
      ),
    );

    final prompt = '''
  Vous êtes un·e expert·e en préparation de soutenances académiques. En vous appuyant uniquement sur le document fourni, produisez une synthèse claire et opérationnelle destinée à aider un·e candidat·e à préparer sa défense.

  Livrables demandés (format court, listes et phrases concises) :
  1) Objectif du mémoire — une seule phrase très claire.
  2) Trois contributions principales (bullet list, 1 ligne chacune).
  3) Méthodologie — description synthétique (3–4 lignes) du protocole et des choix méthodologiques.
  4) Trois résultats clés à mettre en avant (chiffres/indicateurs si présents, 1 ligne chacun).
  5) Trois limitations attendues et une réponse courte à préparer pour chacune.
  6) Plan de diapositives recommandé (6–8 diap.) : titre de chaque diapo + une phrase de 10–20 mots à dire pour la diapo.
  7) Huit questions probables du jury avec réponses très courtes (1–2 phrases).

  Contraintes :
  - N'utilisez que l'information présente dans le document. Si un point n'est pas identifiable, indiquez clairement "Information non trouvée dans le document".
  - Répondez en français, ton professionnel, phrases courtes.

  DOCUMENT:
  """
  $document
  """

  Merci de structurer la réponse avec des en-têtes et des listes pour faciliter la lecture.
  ''';

    try {
      final content = Content.text(prompt.replaceFirst('"""\n  \$document\n  """', '"""\n  ${_prepareDocumentContext(document)}\n  """'));
      final text = await _generateWithContinuations(model, [content], maxContinuations: 3);
      return text.isNotEmpty ? text : 'Impossible de générer des recommandations de soutenance.';
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('not found') || msg.contains('is not found')) {
        return "Erreur Gemini : le modèle '$modelName' est introuvable. Vérifiez les modèles disponibles (ModelService.ListModels).";
      }
      return 'Erreur Gemini : $e';
    }
  }
}

import 'dart:ui';

class SimilarityMatch {
  /// Texte trouvé dans le document source
  final String textA;

  /// Texte similaire trouvé dans le document analysé
  final String textB;

  /// Score de similarité (0 → 1)
  final double similarity;

  /// Niveau de confiance
  final double confidence;

  /// Page dans le document source
  final int? pageA;

  /// Page dans le document analysé
  final int? pageB;

  /// Position exacte dans le document source
  final Rect? boundsA;

  /// Position exacte dans le document analysé
  final Rect? boundsB;

  const SimilarityMatch({
    required this.textA,
    required this.textB,
    required this.similarity,
    this.confidence = 1.0,
    this.pageA,
    this.pageB,
    this.boundsA,
    this.boundsB,
  });

  /// Pourcentage formaté
  String get percentage =>
      "${(similarity * 100).toStringAsFixed(1)} %";

  /// Score sur 100
  double get score => similarity * 100;

  /// Indique si les deux positions PDF sont connues
  bool get hasBounds =>
      boundsA != null && boundsB != null;

  SimilarityMatch copyWith({
    String? textA,
    String? textB,
    double? similarity,
    double? confidence,
    int? pageA,
    int? pageB,
    Rect? boundsA,
    Rect? boundsB,
  }) {
    return SimilarityMatch(
      textA: textA ?? this.textA,
      textB: textB ?? this.textB,
      similarity: similarity ?? this.similarity,
      confidence: confidence ?? this.confidence,
      pageA: pageA ?? this.pageA,
      pageB: pageB ?? this.pageB,
      boundsA: boundsA ?? this.boundsA,
      boundsB: boundsB ?? this.boundsB,
    );
  }

  @override
  String toString() {
    return 'SimilarityMatch('
        'pageA: $pageA, '
        'pageB: $pageB, '
        'similarity: $percentage'
        ')';
  }
}
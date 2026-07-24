class PagePlagiarismScore {

  final int page;

  final double score;

  final int matchesCount;


  PagePlagiarismScore({

    required this.page,

    required this.score,

    required this.matchesCount,

  });


  String get percentage =>

      "${(score * 100).toStringAsFixed(1)} %";


}
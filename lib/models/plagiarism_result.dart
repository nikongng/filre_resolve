import 'similarity_match.dart';

import 'page_plagiarism_score.dart';

import 'plagiarism_level.dart';



class PlagiarismResult {


  final double globalScore;


  final List<SimilarityMatch> matches;


  final List<PagePlagiarismScore> pageScores;


  final PlagiarismLevel level;



  PlagiarismResult({


    required this.globalScore,


    required this.matches,


    required this.pageScores,


    required this.level,


  });





  int get totalMatches =>

      matches.length;





  String get percentage =>

      "${(globalScore * 100).toStringAsFixed(1)} %";





}
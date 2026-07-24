import 'difference.dart';

class CompareResult {
  final int totalPages;
  final int identicalPages;
  final int modifiedPages;
  final List<Difference> differences;

  CompareResult({
    required this.totalPages,
    required this.identicalPages,
    required this.modifiedPages,
    required this.differences,
  });

  double get similarity {
    if (totalPages == 0) return 100;
    return (identicalPages / totalPages) * 100;
  }
}
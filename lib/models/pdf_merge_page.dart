class PdfMergePage {
  final String path;
  final int pageNumber;
  final int rotation;

  const PdfMergePage({
    required this.path,
    required this.pageNumber,
    this.rotation = 0,
  });

  PdfMergePage copyWith({int? rotation}) {
    return PdfMergePage(
      path: path,
      pageNumber: pageNumber,
      rotation: rotation ?? this.rotation,
    );
  }
}

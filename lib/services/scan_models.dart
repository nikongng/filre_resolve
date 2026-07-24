import 'dart:typed_data';

enum ScanEngine { auto, openCv, legacy }

class ScanProcessingException implements Exception {
  const ScanProcessingException(this.message, {this.cause});

  final String message;
  final Object? cause;

  @override
  String toString() => cause == null ? message : '$message ($cause)';
}

class ScanPoint {
  const ScanPoint(this.x, this.y);

  final double x;
  final double y;
}

class DocumentCorners {
  const DocumentCorners({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
    required this.imageWidth,
    required this.imageHeight,
  });

  final ScanPoint topLeft;
  final ScanPoint topRight;
  final ScanPoint bottomRight;
  final ScanPoint bottomLeft;
  final int imageWidth;
  final int imageHeight;

  List<ScanPoint> get points => [topLeft, topRight, bottomRight, bottomLeft];
}

class ScanResult {
  const ScanResult({
    required this.bytes,
    required this.engine,
    this.corners,
    this.fallbackReason,
    this.cornersConfidence,
  });

  final Uint8List bytes;
  final ScanEngine engine;
  final DocumentCorners? corners;
  final Object? fallbackReason;
  final double? cornersConfidence;
}

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dartcv4/dartcv.dart' as cv;

import 'scan_models.dart';

class PerspectiveCorrector {
  Future<Uint8List> correct(Uint8List bytes, DocumentCorners document) async {
    cv.Mat? source;
    try {
      source = await cv.imdecodeAsync(bytes, cv.IMREAD_COLOR);
      if (source.isEmpty) return bytes;
      final points = _order(document.points);
      final width = math
          .max(_distance(points[0], points[1]), _distance(points[3], points[2]))
          .round()
          .clamp(1, 12000)
          .toInt();
      final height = math
          .max(_distance(points[0], points[3]), _distance(points[1], points[2]))
          .round()
          .clamp(1, 12000)
          .toInt();
      if (width * height > 18 * 1000 * 1000) {
        final factor = math.sqrt((18 * 1000 * 1000) / (width * height));
        final boundedWidth = (width * factor).round();
        final boundedHeight = (height * factor).round();
        return _warp(source, points, boundedWidth, boundedHeight);
      }
      return _warp(source, points, width, height);
    } finally {
      source?.dispose();
    }
  }

  Future<Uint8List> _warp(
    cv.Mat source,
    List<ScanPoint> points,
    int width,
    int height,
  ) async {
    final sourcePointValues = [
      cv.Point2f(points[0].x, points[0].y),
      cv.Point2f(points[1].x, points[1].y),
      cv.Point2f(points[2].x, points[2].y),
      cv.Point2f(points[3].x, points[3].y),
    ];
    final targetPointValues = [
      cv.Point2f(0, 0),
      cv.Point2f(width - 1, 0),
      cv.Point2f(width - 1, height - 1),
      cv.Point2f(0, height - 1),
    ];
    final sourcePoints = cv.VecPoint2f.fromList(sourcePointValues);
    final targetPoints = cv.VecPoint2f.fromList(targetPointValues);
    for (final point in sourcePointValues) {
      point.dispose();
    }
    for (final point in targetPointValues) {
      point.dispose();
    }
    cv.Mat? transform;
    cv.Mat? corrected;
    try {
      transform = await cv.getPerspectiveTransform2fAsync(
        sourcePoints,
        targetPoints,
      );
      corrected = await cv.warpPerspectiveAsync(source, transform, (
        width,
        height,
      ));
      final encoded = await cv.imencodeAsync('.png', corrected);
      if (!encoded.$1 || encoded.$2.isEmpty) {
        throw StateError('OpenCV n’a pas pu encoder la perspective corrigée.');
      }
      return encoded.$2;
    } finally {
      corrected?.dispose();
      transform?.dispose();
      sourcePoints.dispose();
      targetPoints.dispose();
    }
  }

  List<ScanPoint> _order(List<ScanPoint> points) {
    final sorted = [...points]
      ..sort((a, b) => (a.x + a.y).compareTo(b.x + b.y));
    final remaining = sorted.sublist(1, 3)
      ..sort((a, b) => (a.y - a.x).compareTo(b.y - b.x));
    return [sorted.first, remaining.first, sorted.last, remaining.last];
  }

  double _distance(ScanPoint first, ScanPoint second) {
    return math.sqrt(
      math.pow(first.x - second.x, 2) + math.pow(first.y - second.y, 2),
    );
  }
}

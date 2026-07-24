import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dartcv4/dartcv.dart' as cv;

import 'scan_models.dart';

export 'scan_models.dart' show DocumentCorners, ScanPoint;

class DocumentDetectionResult {
  const DocumentDetectionResult({
    required this.corners,
    required this.confidence,
  });

  final DocumentCorners corners;
  final double confidence;
}

class DocumentDetector {
  DocumentDetector({
    this.maxDetectionDimension = 1800,
    this.borderMarginRatio = .04,
  });

  final int maxDetectionDimension;
  final double borderMarginRatio;

  Future<DocumentCorners?> detect(Uint8List bytes, {bool smooth = true}) async {
    final result = await detectDetailed(bytes, smooth: smooth);
    return result?.corners;
  }

  Future<DocumentDetectionResult?> detectDetailed(Uint8List bytes, {bool smooth = true}) async {
    cv.Mat? source;
    cv.Mat? working;
    cv.Mat? gray;
    cv.Mat? blurred;
    cv.Mat? edges;
    cv.Contours? contours;
    cv.VecVec4i? hierarchy;
    final candidates = <_Candidate>[];
    try {
      source = await cv.imdecodeAsync(bytes, cv.IMREAD_COLOR);
      if (source.isEmpty) return null;

      final sourceWidth = source.cols;
      final sourceHeight = source.rows;
      final scale = _scale(sourceWidth, sourceHeight);
      working = scale == 1
          ? source
          : await cv.resizeAsync(source, (
              (sourceWidth * scale).round(),
              (sourceHeight * scale).round(),
            ));

      gray = await cv.cvtColorAsync(working, cv.COLOR_BGR2GRAY);
      final filtered = await cv.bilateralFilterAsync(gray, 9, 75, 75);
      blurred = await cv.gaussianBlurAsync(filtered, (5, 5), 0);
      final thresholded = await cv.adaptiveThresholdAsync(
        blurred,
        255,
        cv.ADAPTIVE_THRESH_GAUSSIAN_C,
        cv.THRESH_BINARY,
        15,
        10,
      );
      final kernel = await cv.getStructuringElementAsync(cv.MORPH_RECT, (5, 5));
      final closed = await cv.morphologyExAsync(thresholded, cv.MORPH_CLOSE, kernel);
      edges = await cv.cannyAsync(closed, 30, 120);
      final result = await cv.findContoursAsync(
        edges,
        cv.RETR_EXTERNAL,
        cv.CHAIN_APPROX_SIMPLE,
      );
      contours = result.$1;
      hierarchy = result.$2;

      final imageArea = working.cols * working.rows;
      final minimumArea = imageArea * .05;
      for (final contour in contours) {
        final perimeter = await cv.arcLengthAsync(contour, true);
        if (perimeter <= 0) continue;
        final polygon = await cv.approxPolyDPAsync(
          contour,
          perimeter * .02,
          true,
        );
        try {
          if (polygon.length != 4 ||
              !_isConvexQuadrilateral(polygon, working.cols, working.rows)) {
            continue;
          }
          final area = (await cv.contourAreaAsync(polygon)).abs();
          if (area < minimumArea) continue;
          final points = [for (var i = 0; i < 4; i++) polygon[i]];
          if (_touchesImageBorder(points, working.cols, working.rows) && area < imageArea * .92) {
            continue;
          }

          final score = await _scoreCandidate(
            polygon,
            gray,
            area,
            imageArea,
            working.cols,
            working.rows,
          );
          candidates.add(_Candidate(polygon.clone(), score));
          candidates.sort((a, b) => b.score.compareTo(a.score));
          while (candidates.length > 5) {
            candidates.removeLast().dispose();
          }
        } finally {
          polygon.dispose();
        }
      }

      if (candidates.isEmpty) return null;

      if (!smooth) {
        final best = candidates.first;
        final factor = 1 / scale;
        final ordered = _order([
          for (var i = 0; i < 4; i++)
            ScanPoint(best.polygon[i].x * factor, best.polygon[i].y * factor),
        ]);
        return DocumentDetectionResult(
          corners: DocumentCorners(
            topLeft: ordered[0],
            topRight: ordered[1],
            bottomRight: ordered[2],
            bottomLeft: ordered[3],
            imageWidth: sourceWidth,
            imageHeight: sourceHeight,
          ),
          confidence: best.score,
        );
      }

      // Smooth corner positions by averaging the top candidates weighted by score.
      final topCount = math.min(3, candidates.length);
      final topCandidates = candidates.sublist(0, topCount);
      final totalWeight = topCandidates.fold<double>(0, (s, c) => s + c.score);

      List<ScanPoint> averagedPoints() {
        // For each candidate, get an ordered list of ScanPoint (consistent ordering)
        final orderedLists = <List<ScanPoint>>[];
        for (final c in topCandidates) {
          final pts = [for (var i = 0; i < 4; i++) ScanPoint(c.polygon[i].x.toDouble(), c.polygon[i].y.toDouble())];
          orderedLists.add(_order(pts));
        }

        return List.generate(4, (i) {
          double sx = 0, sy = 0;
          for (var j = 0; j < orderedLists.length; j++) {
            final weight = topCandidates[j].score;
            sx += orderedLists[j][i].x * weight;
            sy += orderedLists[j][i].y * weight;
          }
          return ScanPoint(sx / totalWeight, sy / totalWeight);
        });
      }

      final factor = 1 / scale;
      final averaged = averagedPoints();
      final ordered = _order([
        for (var i = 0; i < 4; i++) ScanPoint(averaged[i].x * factor, averaged[i].y * factor),
      ]);

      // Use the best score as confidence but clamp with the averaged candidates mean
      final meanScore = topCandidates.fold<double>(0, (s, c) => s + c.score) / topCandidates.length;
      final confidence = ((topCandidates.first.score * 0.6) + (meanScore * 0.4)).clamp(0.0, 1.0);

      return DocumentDetectionResult(
        corners: DocumentCorners(
          topLeft: ordered[0],
          topRight: ordered[1],
          bottomRight: ordered[2],
          bottomLeft: ordered[3],
          imageWidth: sourceWidth,
          imageHeight: sourceHeight,
        ),
        confidence: confidence,
      );
    } finally {
      for (final candidate in candidates) {
        candidate.dispose();
      }
      contours?.dispose();
      hierarchy?.dispose();
      edges?.dispose();
      blurred?.dispose();
      gray?.dispose();
      source?.dispose();
      working?.dispose();
    }
  }

  Future<double> _scoreCandidate(
    cv.VecPoint polygon,
    cv.Mat gray,
    double area,
    int imageArea,
    int width,
    int height,
  ) async {
    final points = [
      for (var i = 0; i < polygon.length; i++)
        ScanPoint(polygon[i].x.toDouble(), polygon[i].y.toDouble()),
    ];
    final ordered = _order(points);
    final sizeScore = (area / imageArea / .65).clamp(0.0, 1.0).toDouble();
    final borderScore = _borderScore(points, width, height);
    final angleScore = _angleScore(ordered);
    final ratioScore = _ratioScore(ordered);
    final content = await _contentScore(polygon, gray, width, height);
    final score =
        .24 * sizeScore +
        .22 * borderScore +
        .20 * content.contrast +
        .16 * content.texture +
        .12 * angleScore +
        .06 * ratioScore;
    final uniformPenalty =
        content.contrast < .025 &&
            content.texture < .08 &&
            area / imageArea > .72
        ? .35
        : 0.0;
    return (score - uniformPenalty).clamp(0.0, 1.0).toDouble();
  }

  Future<_ContentScore> _contentScore(
    cv.VecPoint polygon,
    cv.Mat gray,
    int width,
    int height,
  ) async {
    cv.Mat? mask;
    cv.Mat? outsideMask;
    cv.VecVecPoint? polygons;
    cv.Scalar? color;
    try {
      mask = cv.Mat.zeros(height, width, cv.MatType.CV_8UC1);
      polygons = cv.VecVecPoint.fromVecPoint(polygon);
      color = cv.Scalar.all(255);
      await cv.fillPolyAsync(mask, polygons, color);
      outsideMask = await cv.bitwiseNOTAsync(mask);
      final interior = await cv.meanStdDevAsync(gray, mask: mask);
      final exterior = await cv.meanStdDevAsync(gray, mask: outsideMask);
      final contrast = ((interior.$1.val1 - exterior.$1.val1).abs() / 255)
          .clamp(0.0, 1.0);
      final texture = (interior.$2.val1 / 64).clamp(0.0, 1.0);
      interior.$1.dispose();
      interior.$2.dispose();
      exterior.$1.dispose();
      exterior.$2.dispose();
      return _ContentScore(contrast.toDouble(), texture.toDouble());
    } finally {
      color?.dispose();
      polygons?.dispose();
      outsideMask?.dispose();
      mask?.dispose();
    }
  }

  bool _touchesImageBorder(List<cv.Point> points, int width, int height) {
    final hardMarginX = width * .01;
    final hardMarginY = height * .01;
    return points.any(
      (point) =>
          point.x <= hardMarginX ||
          point.y <= hardMarginY ||
          point.x >= width - hardMarginX ||
          point.y >= height - hardMarginY,
    );
  }

  double _borderScore(List<ScanPoint> points, int width, int height) {
    final distances = [
      for (final point in points) point.x,
      for (final point in points) point.y,
      for (final point in points) width - point.x,
      for (final point in points) height - point.y,
    ];
    final nearest = distances.reduce(math.min);
    return (nearest / (math.min(width, height) * borderMarginRatio))
        .clamp(0.0, 1.0)
        .toDouble();
  }

  double _angleScore(List<ScanPoint> points) {
    var total = 0.0;
    for (var i = 0; i < 4; i++) {
      final previous = points[(i + 3) % 4];
      final current = points[i];
      final next = points[(i + 1) % 4];
      final firstX = previous.x - current.x;
      final firstY = previous.y - current.y;
      final secondX = next.x - current.x;
      final secondY = next.y - current.y;
      final denominator = math.sqrt(
        (firstX * firstX + firstY * firstY) *
            (secondX * secondX + secondY * secondY),
      );
      if (denominator == 0) return 0;
      final cosine = ((firstX * secondX + firstY * secondY) / denominator)
          .abs();
      total += 1 - cosine.clamp(0.0, 1.0);
    }
    return (total / 4).clamp(0.0, 1.0).toDouble();
  }

  double _ratioScore(List<ScanPoint> points) {
    final width = math.max(
      _distance(points[0], points[1]),
      _distance(points[3], points[2]),
    );
    final height = math.max(
      _distance(points[0], points[3]),
      _distance(points[1], points[2]),
    );
    final ratio = width > height ? width / height : height / width;
    if (ratio < .2 || ratio > 5) return 0;
    final common = [.707, 1.0, 1.414];
    final distance = common
        .map((value) => (math.log(ratio) - math.log(1 / value)).abs())
        .reduce(math.min);
    return (1 - distance / 1.4).clamp(0.0, 1.0).toDouble();
  }

  bool _isConvexQuadrilateral(cv.VecPoint polygon, int width, int height) {
    final points = [for (var i = 0; i < polygon.length; i++) polygon[i]];
    for (final point in points) {
      if (point.x < 0 || point.y < 0 || point.x > width || point.y > height) {
        return false;
      }
    }
    var sign = 0;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final b = points[(i + 1) % points.length];
      final c = points[(i + 2) % points.length];
      final cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      if (cross.abs() < 1) return false;
      final current = cross > 0 ? 1 : -1;
      if (sign == 0) sign = current;
      if (current != sign) return false;
    }
    return true;
  }

  double _scale(int width, int height) {
    final largest = width > height ? width : height;
    return largest <= maxDetectionDimension
        ? 1
        : maxDetectionDimension / largest;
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

class _Candidate {
  _Candidate(this.polygon, this.score);

  final cv.VecPoint polygon;
  final double score;

  void dispose() => polygon.dispose();
}

class _ContentScore {
  const _ContentScore(this.contrast, this.texture);

  final double contrast;
  final double texture;
}

/// Helper to run detection inside an isolate. Returns a serializable map or null.
Future<Map<String, dynamic>?> detectDocumentIsolate(Uint8List bytes, bool smooth) async {
  final detector = DocumentDetector();
  final result = await detector.detectDetailed(bytes, smooth: smooth);
  if (result == null) return null;
  final c = result.corners;
  return {
    'confidence': result.confidence,
    'topLeft': [c.topLeft.x, c.topLeft.y],
    'topRight': [c.topRight.x, c.topRight.y],
    'bottomRight': [c.bottomRight.x, c.bottomRight.y],
    'bottomLeft': [c.bottomLeft.x, c.bottomLeft.y],
    'imageWidth': c.imageWidth,
    'imageHeight': c.imageHeight,
  };
}

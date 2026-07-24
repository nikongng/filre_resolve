import 'dart:typed_data';

import 'document_detector.dart';
import 'image_enhancer.dart';
import 'perspective_corrector.dart';
import 'scan_models.dart';

class OpenCvScanPipeline {
  OpenCvScanPipeline({
    DocumentDetector? detector,
    PerspectiveCorrector? corrector,
    ImageEnhancer? enhancer,
  }) : detector = detector ?? DocumentDetector(),
       corrector = corrector ?? PerspectiveCorrector(),
       enhancer = enhancer ?? ImageEnhancer();

  final DocumentDetector detector;
  final PerspectiveCorrector corrector;
  final ImageEnhancer enhancer;

  Future<ScanResult> process(
    Uint8List bytes, {
    String mode = 'Couleur',
    double brightness = 0,
    double contrast = 1,
    bool smoothDetection = true,
  }) async {
    final detection = await detector.detectDetailed(bytes, smooth: smoothDetection);
    if (detection == null) {
      throw const ScanProcessingException('Aucun document détecté par OpenCV.');
    }
    final corners = detection.corners;
    final corrected = await corrector.correct(bytes, corners);
    final enhanced = await enhancer.enhance(
      corrected,
      mode: mode,
      brightness: brightness,
      contrast: contrast,
    );
    return ScanResult(
      bytes: enhanced,
      engine: ScanEngine.openCv,
      corners: corners,
      cornersConfidence: detection.confidence,
    );
  }

  Future<Uint8List> enhanceOnly(
    Uint8List bytes, {
    String mode = 'Couleur',
    double brightness = 0,
    double contrast = 1,
  }) {
    return enhancer.enhance(
      bytes,
      mode: mode,
      brightness: brightness,
      contrast: contrast,
    );
  }
}

import 'dart:typed_data';

import 'package:dartcv4/dartcv.dart' as cv;

class ImageEnhancer {
  Future<Uint8List> enhance(
    Uint8List bytes, {
    String mode = 'Couleur',
    double brightness = 0,
    double contrast = 1,
  }) async {
    cv.Mat? source;
    cv.Mat? denoised;
    cv.Mat? gray;
    cv.Mat? output;
    cv.Mat? kernel;
    cv.Mat? background;
    try {
      source = await cv.imdecodeAsync(bytes, cv.IMREAD_COLOR);
      if (source.isEmpty) return bytes;
      final normalizedMode = mode.toLowerCase();
      if (normalizedMode.contains('noir') || normalizedMode == 'n&b') {
        gray = await cv.cvtColorAsync(source, cv.COLOR_BGR2GRAY);
        kernel = await cv.getStructuringElementAsync(cv.MORPH_ELLIPSE, (
          21,
          21,
        ));
        background = await cv.morphologyExAsync(gray, cv.MORPH_CLOSE, kernel);
        output = await cv.adaptiveThresholdAsync(
          background,
          255,
          cv.ADAPTIVE_THRESH_GAUSSIAN_C,
          cv.THRESH_BINARY,
          21,
          10,
        );
      } else if (normalizedMode.contains('gris')) {
        gray = await cv.cvtColorAsync(source, cv.COLOR_BGR2GRAY);
        output = gray;
      } else {
        denoised = await cv.fastNlMeansDenoisingColoredAsync(
          source,
          h: 3,
          hColor: 3,
        );
        output = await cv.detailEnhanceAsync(denoised, sigmaS: 10, sigmaR: .15);
      }
      if (brightness != 0 || contrast != 1) {
        output = await cv.convertScaleAbsAsync(
          output,
          alpha: contrast,
          beta: brightness * 255,
        );
      }
      final outputImage = output;
      if (outputImage.isEmpty) return bytes;
      final encoded = await cv.imencodeAsync('.png', outputImage);
      if (!encoded.$1 || encoded.$2.isEmpty) {
        throw StateError('OpenCV n’a pas pu encoder l’image améliorée.');
      }
      return encoded.$2;
    } finally {
      if (!identical(output, background) && !identical(output, gray)) {
        output?.dispose();
      }
      background?.dispose();
      gray?.dispose();
      denoised?.dispose();
      kernel?.dispose();
      source?.dispose();
    }
  }
}

import 'dart:typed_data';

import 'package:image/image.dart' as img;

class LegacyScanPipeline {
  Uint8List process(Uint8List bytes, {String colorMode = 'Couleur'}) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    final cropped = detectAndCrop(decoded);
    return encode(cropped, colorMode: colorMode);
  }

  Uint8List enhanceOnly(Uint8List bytes, {String colorMode = 'Couleur'}) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    return encode(applyColorMode(decoded, colorMode), colorMode: 'Couleur');
  }

  Uint8List applyFilter(
    Uint8List bytes,
    String filter, {
    double brightness = 0,
    double contrast = 1,
  }) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    img.Image result = decoded;
    if (filter == 'Grayscale' ||
        filter == 'Niveaux de gris' ||
        filter == 'B&W' ||
        filter == 'N&B') {
      result = img.grayscale(result);
    }
    result = img.adjustColor(
      result,
      brightness: brightness,
      contrast: contrast,
    );
    return Uint8List.fromList(img.encodePng(result, level: 6));
  }

  Uint8List cropToBounds(
    Uint8List bytes, {
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return bytes;
    final x = (decoded.width * left)
        .round()
        .clamp(0, decoded.width - 1)
        .toInt();
    final y = (decoded.height * top)
        .round()
        .clamp(0, decoded.height - 1)
        .toInt();
    final width = (decoded.width * (right - left))
        .round()
        .clamp(1, decoded.width - x)
        .toInt();
    final height = (decoded.height * (bottom - top))
        .round()
        .clamp(1, decoded.height - y)
        .toInt();
    return Uint8List.fromList(
      img.encodePng(
        img.copyCrop(decoded, x: x, y: y, width: width, height: height),
        level: 6,
      ),
    );
  }

  Uint8List encode(img.Image image, {String colorMode = 'Couleur'}) {
    return Uint8List.fromList(
      img.encodePng(applyColorMode(image, colorMode), level: 6),
    );
  }

  img.Image applyColorMode(img.Image source, String colorMode) {
    if (colorMode == 'Noir et blanc' || colorMode == 'Niveau de gris') {
      return img.grayscale(source);
    }
    return img.adjustColor(source, contrast: 1.08, brightness: 1.02);
  }

  img.Image detectAndCrop(img.Image source) {
    if (source.width < 80 || source.height < 80) return source;
    final step = ((source.width + source.height) / 1800)
        .ceil()
        .clamp(1, 8)
        .toInt();
    final cornerSize =
        (source.width < source.height ? source.width : source.height) ~/ 18;
    var red = 0.0;
    var green = 0.0;
    var blue = 0.0;
    var samples = 0;
    for (final point in [
      (0, 0),
      (source.width - cornerSize, 0),
      (0, source.height - cornerSize),
      (source.width - cornerSize, source.height - cornerSize),
    ]) {
      for (var y = point.$2; y < point.$2 + cornerSize; y += step) {
        for (var x = point.$1; x < point.$1 + cornerSize; x += step) {
          final pixel = source.getPixel(x, y);
          red += pixel.r;
          green += pixel.g;
          blue += pixel.b;
          samples++;
        }
      }
    }
    if (samples == 0) return source;
    red /= samples;
    green /= samples;
    blue /= samples;
    var left = source.width;
    var top = source.height;
    var right = 0;
    var bottom = 0;
    for (var y = 0; y < source.height; y += step) {
      for (var x = 0; x < source.width; x += step) {
        final pixel = source.getPixel(x, y);
        final distance =
            (pixel.r - red).abs() +
            (pixel.g - green).abs() +
            (pixel.b - blue).abs();
        if (distance > 54) {
          left = x < left ? x : left;
          top = y < top ? y : top;
          right = x > right ? x : right;
          bottom = y > bottom ? y : bottom;
        }
      }
    }
    if (right <= left || bottom <= top) return source;
    final detectedWidth = right - left;
    final detectedHeight = bottom - top;
    final detectedArea = detectedWidth * detectedHeight;
    final sourceArea = source.width * source.height;
    final cornerBrightness = (red + green + blue) / 3;
    if (cornerBrightness > 190 &&
        detectedWidth < source.width * .68 &&
        detectedHeight < source.height * .68 &&
        detectedArea < sourceArea * .45) {
      return source;
    }
    final marginX = (detectedWidth * .03).round();
    final marginY = (detectedHeight * .03).round();
    left = (left - marginX).clamp(0, source.width - 1).toInt();
    top = (top - marginY).clamp(0, source.height - 1).toInt();
    right = (right + marginX).clamp(left + 1, source.width - 1).toInt();
    bottom = (bottom + marginY).clamp(top + 1, source.height - 1).toInt();
    return img.copyCrop(
      source,
      x: left,
      y: top,
      width: right - left + 1,
      height: bottom - top + 1,
    );
  }
}

import 'dart:async';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
// path_provider and dart:io not required here
import 'package:image/image.dart' as img;
import 'dart:isolate';

import '../services/document_detector.dart';

class CameraCaptureScreen extends StatefulWidget {
  const CameraCaptureScreen({
    Key? key,
    this.smoothing = true,
    this.confidenceThreshold = 0.8,
    this.stableFramesRequired = 3,
  }) : super(key: key);

  final bool smoothing;
  final double confidenceThreshold;
  final int stableFramesRequired;

  @override
  State<CameraCaptureScreen> createState() => _CameraCaptureScreenState();
}

class _CornersPainter extends CustomPainter {
  _CornersPainter({required this.corners, required this.imageWidth, required this.imageHeight, required this.confidence, required this.threshold});

  final DocumentCorners corners;
  final int imageWidth;
  final int imageHeight;
  final double confidence;
  final double threshold;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = confidence >= threshold ? Colors.greenAccent : Colors.yellowAccent;

    final scaleX = size.width / imageWidth;
    final scaleY = size.height / imageHeight;

    final points = [
      Offset(corners.topLeft.x * scaleX, corners.topLeft.y * scaleY),
      Offset(corners.topRight.x * scaleX, corners.topRight.y * scaleY),
      Offset(corners.bottomRight.x * scaleX, corners.bottomRight.y * scaleY),
      Offset(corners.bottomLeft.x * scaleX, corners.bottomLeft.y * scaleY),
    ];

    final path = Path()..addPolygon(points, true);
    canvas.drawPath(path, paint);

    for (final p in points) {
      canvas.drawCircle(p, 6, Paint()..color = Colors.white..style = PaintingStyle.fill);
      canvas.drawCircle(p, 4, Paint()..color = Colors.black..style = PaintingStyle.fill);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class _CameraCaptureScreenState extends State<CameraCaptureScreen> {
  CameraController? _controller;
  bool _streaming = false;
  bool _isCapturing = false;
  double _lastConfidence = 0.0;
  int _consecutiveAbove = 0;
  List<CameraDescription> _cameras = [];
  DocumentCorners? _lastCorners;

  int _lastProcessed = 0;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) return;
      _controller = CameraController(_cameras.first, ResolutionPreset.medium, enableAudio: false);
      await _controller!.initialize();
      if (!mounted) return;
      setState(() {});
      _startImageStream();
    } catch (e) {
      // fail silently and pop with null
      if (mounted) Navigator.of(context).pop(null);
    }
  }

  void _startImageStream() {
    if (_controller == null || !_controller!.value.isInitialized) return;
    _streaming = true;
    _controller!.startImageStream((CameraImage image) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      if (now - _lastProcessed < 400) return; // throttle
      _lastProcessed = now;
      if (_isCapturing) return;
      _isCapturing = true;
      try {
        var bytes = _cameraImageToJpeg(image);
        // downscale for faster detection
        bytes = _downscaleForDetection(bytes, maxDimension: 1000);
        final map = await Isolate.run(() => detectDocumentIsolate(bytes, widget.smoothing));
        DocumentDetectionResult? detection;
        if (map != null) {
          final corners = DocumentCorners(
            topLeft: ScanPoint((map['topLeft'][0] as num).toDouble(), (map['topLeft'][1] as num).toDouble()),
            topRight: ScanPoint((map['topRight'][0] as num).toDouble(), (map['topRight'][1] as num).toDouble()),
            bottomRight: ScanPoint((map['bottomRight'][0] as num).toDouble(), (map['bottomRight'][1] as num).toDouble()),
            bottomLeft: ScanPoint((map['bottomLeft'][0] as num).toDouble(), (map['bottomLeft'][1] as num).toDouble()),
            imageWidth: (map['imageWidth'] as int),
            imageHeight: (map['imageHeight'] as int),
          );
          detection = DocumentDetectionResult(corners: corners, confidence: (map['confidence'] as num).toDouble());
        }
        final confidence = detection?.confidence ?? 0.0;
        _lastConfidence = confidence;
        _lastCorners = detection?.corners;
        if (confidence >= widget.confidenceThreshold) {
          _consecutiveAbove++;
        } else {
          _consecutiveAbove = 0;
        }
        if (_consecutiveAbove >= widget.stableFramesRequired) {
          await _stopAndReturn(bytes);
        } else if (mounted) {
          setState(() {});
        }
      } catch (_) {
        // ignore
      } finally {
        _isCapturing = false;
      }
    });
  }

  Future<void> _stopAndReturn(Uint8List bytes) async {
    if (_streaming) {
      try {
        await _controller?.stopImageStream();
      } catch (_) {}
      _streaming = false;
    }
    try {
      await _controller?.dispose();
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pop(bytes);
  }

  @override
  void dispose() {
    if (_streaming) {
      try {
        _controller?.stopImageStream();
      } catch (_) {}
      _streaming = false;
    }
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return Scaffold(
        appBar: AppBar(title: const Text('Caméra')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Caméra')),
      body: Stack(children: [
        LayoutBuilder(builder: (context, constraints) {
          return Stack(children: [
            CameraPreview(_controller!),
            if (_lastCorners != null)
              Positioned.fill(
                child: CustomPaint(
                  painter: _CornersPainter(
                    corners: _lastCorners!,
                    imageWidth: _lastCorners!.imageWidth,
                    imageHeight: _lastCorners!.imageHeight,
                    confidence: _lastConfidence,
                    threshold: widget.confidenceThreshold,
                  ),
                ),
              ),
          ]);
        }),
        Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child: Column(children: [
            LinearProgressIndicator(value: _lastConfidence),
            const SizedBox(height: 8),
            Text('Confiance: ${(_lastConfidence * 100).toStringAsFixed(0)}%'),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () async {
                // manual capture
                  try {
                    // capture current frame via takePicture as fallback
                    final file = await _controller!.takePicture();
                    final bytes = await file.readAsBytes();
                    await _stopAndReturn(bytes);
                  } catch (_) {}
              },
              child: const Text('Capturer maintenant'),
            ),
          ]),
        ),
      ]),
    );
  }

  Uint8List _cameraImageToJpeg(CameraImage image) {
    // Handle common formats: YUV420 and BGRA
    if (image.format.group == ImageFormatGroup.yuv420) {
      final width = image.width;
      final height = image.height;
      final uvRowStride = image.planes[1].bytesPerRow;
      final uvPixelStride = image.planes[1].bytesPerPixel ?? 1;

      final imgImg = img.Image(width: width, height: height);
      final yPlane = image.planes[0].bytes;
      final uPlane = image.planes[1].bytes;
      final vPlane = image.planes[2].bytes;

      for (var h = 0; h < height; h++) {
        for (var w = 0; w < width; w++) {
          final yp = h * image.planes[0].bytesPerRow + w;
          final uvIndex = (h ~/ 2) * uvRowStride + (w ~/ 2) * uvPixelStride;
          final y = yPlane[yp];
          final u = uPlane[uvIndex];
          final v = vPlane[uvIndex];
          final rgb = _yuvToRgb(y, u, v);
          imgImg.setPixelRgba(w, h, rgb[0], rgb[1], rgb[2], 255);
        }
      }
      // resize to a reasonable detection size to speed up processing
      return Uint8List.fromList(img.encodeJpg(imgImg, quality: 75));
    }

    // BGRA
    if (image.format.group == ImageFormatGroup.bgra8888 || image.planes.length == 1) {
      final plane = image.planes[0];
      final bytes = plane.bytes;
      final width = image.width;
      final height = image.height;
      final imgImg = img.Image.fromBytes(width: width, height: height, bytes: bytes.buffer, order: img.ChannelOrder.bgra);
      return Uint8List.fromList(img.encodeJpg(imgImg, quality: 85));
    }

    // Fallback: empty
    return Uint8List(0);
  }

  List<int> _yuvToRgb(int y, int u, int v) {
    final yf = (y & 0xff).toDouble();
    final uf = (u & 0xff).toDouble() - 128.0;
    final vf = (v & 0xff).toDouble() - 128.0;
    var r = (yf + 1.403 * vf).round();
    var g = (yf - 0.344 * uf - 0.714 * vf).round();
    var b = (yf + 1.773 * uf).round();
    r = r.clamp(0, 255);
    g = g.clamp(0, 255);
    b = b.clamp(0, 255);
    return [r, g, b];
  }

  Uint8List _downscaleForDetection(Uint8List bytes, {int maxDimension = 1000}) {
    try {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return bytes;
      final largest = decoded.width > decoded.height ? decoded.width : decoded.height;
      if (largest <= maxDimension) return bytes;
      final scale = maxDimension / largest;
      final targetW = (decoded.width * scale).round();
      final targetH = (decoded.height * scale).round();
      final resized = img.copyResize(decoded, width: targetW, height: targetH);
      return Uint8List.fromList(img.encodeJpg(resized, quality: 75));
    } catch (_) {
      return bytes;
    }
  }
}

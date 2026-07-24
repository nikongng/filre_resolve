import 'dart:io';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:path_provider/path_provider.dart';
import '../database/db_helper.dart';
import '../models/history_item.dart';
import 'pdf_file_guard.dart';
import 'package:path/path.dart' as p;

class NumberingService {
  // Format pour centrer le texte
  final PdfStringFormat _centerFormat = PdfStringFormat(
    alignment: PdfTextAlignment.center,
    lineAlignment: PdfVerticalAlignment.middle,
  );

  Future<String?> addPageNumbers({
    required String inputPath,
    required String format,
    required String position,
  }) async {
    try {
      await PdfFileGuard.ensureReadable(inputPath);
      final File file = File(inputPath);
      final Uint8List bytes = await file.readAsBytes();
      final PdfDocument document = PdfDocument(inputBytes: bytes);

      for (int i = 0; i < document.pages.count; i++) {
        final PdfPage page = document.pages[i];
        final size = page.size;

        Offset offset;
        switch (position) {
          case 'top_right': offset = Offset(size.width - 80, 20); break;
          case 'top_center': offset = Offset((size.width / 2) - 15, 20); break;
          case 'bottom_right': offset = Offset(size.width - 80, size.height - 30); break;
          case 'bottom_center': offset = Offset((size.width / 2) - 15, size.height - 30); break;
          case 'bottom_left': offset = Offset(20, size.height - 30); break;
          default: offset = const Offset(20, 20); break;
        }

        if (format == 'red_hex') {
          double cx = offset.dx;
          double cy = offset.dy + 10;
          page.graphics.drawPolygon(
            <Offset>[Offset(cx, cy - 12), Offset(cx + 10.4, cy - 6), Offset(cx + 10.4, cy + 6), Offset(cx, cy + 12), Offset(cx - 10.4, cy + 6), Offset(cx - 10.4, cy - 6)],
            brush: PdfSolidBrush(PdfColor(200, 0, 0))
          );
          page.graphics.drawRectangle(bounds: Rect.fromLTWH(cx + 5, offset.dy, 45, 20), pen: PdfPen(PdfColor(200, 0, 0), width: 2));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(200, 0, 0)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(cx + 5, offset.dy, 45, 20));

        } else if (format == 'gold_ribbon') {
          page.graphics.drawRectangle(bounds: Rect.fromLTWH(offset.dx - 5, offset.dy - 5, 40, 30), brush: PdfSolidBrush(PdfColor(253, 245, 230)), pen: PdfPen(PdfColor(218, 165, 32), width: 2));
          page.graphics.drawPolygon(<Offset>[Offset(offset.dx - 15, offset.dy + 15), Offset(offset.dx + 45, offset.dy + 15), Offset(offset.dx + 45, offset.dy + 30), Offset(offset.dx + 35, offset.dy + 22), Offset(offset.dx - 5, offset.dy + 22), Offset(offset.dx - 15, offset.dy + 30)], brush: PdfSolidBrush(PdfColor(218, 165, 32)));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(0, 0, 0)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(offset.dx - 5, offset.dy - 5, 40, 30));

        } else if (format == 'gold_plaque') {
          double dx = offset.dx - 10;
          double dy = offset.dy - 5;
          page.graphics.drawPolygon(<Offset>[Offset(dx + 5, dy), Offset(dx + 45, dy), Offset(dx + 50, dy + 5), Offset(dx + 50, dy + 25), Offset(dx + 45, dy + 30), Offset(dx + 5, dy + 30), Offset(dx, dy + 25), Offset(dx, dy + 5)], brush: PdfSolidBrush(PdfColor(218, 165, 32)), pen: PdfPen(PdfColor(184, 134, 11), width: 1.5));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(255, 255, 255)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(dx, dy, 50, 30));

        } else if (format == 'gold_seal') {
          page.graphics.drawEllipse(Rect.fromLTWH(offset.dx - 5, offset.dy - 5, 35, 35), brush: PdfSolidBrush(PdfColor(218, 165, 32)));
          page.graphics.drawEllipse(Rect.fromLTWH(offset.dx - 1, offset.dy - 1, 27, 27), pen: PdfPen(PdfColor(0, 0, 0), width: 2));
          page.graphics.drawEllipse(Rect.fromLTWH(offset.dx + 2, offset.dy + 2, 21, 21), pen: PdfPen(PdfColor(255, 255, 255), width: 0.5));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(0, 0, 0)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(offset.dx - 5, offset.dy - 5, 35, 35));

        } else if (format == 'heart_pink') {
          double cx = offset.dx + 15; double cy = offset.dy + 15; final PdfColor pink = PdfColor(255, 20, 147);
          page.graphics.drawEllipse(Rect.fromLTWH(cx - 15, cy - 15, 16, 16), brush: PdfSolidBrush(pink));
          page.graphics.drawEllipse(Rect.fromLTWH(cx - 1, cy - 15, 16, 16), brush: PdfSolidBrush(pink));
          page.graphics.drawPolygon(<Offset>[Offset(cx - 15, cy - 6), Offset(cx + 15, cy - 6), Offset(cx, cy + 15)], brush: PdfSolidBrush(pink));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(255, 255, 255)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(cx - 15, cy - 15, 30, 30));

        } else if (format == 'shield_emerald') {
          double cx = offset.dx + 15; double cy = offset.dy + 10;
          page.graphics.drawPolygon(<Offset>[Offset(cx - 18, cy - 15), Offset(cx + 18, cy - 15), Offset(cx + 18, cy + 5), Offset(cx, cy + 22), Offset(cx - 18, cy + 5)], brush: PdfSolidBrush(PdfColor(0, 150, 136)), pen: PdfPen(PdfColor(192, 192, 192), width: 2));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(255, 255, 255)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(cx - 18, cy - 15, 36, 37));

        } else if (format == 'diamond_sapphire') {
          double cx = offset.dx + 15; double cy = offset.dy + 10;
          page.graphics.drawPolygon(<Offset>[Offset(cx, cy - 22), Offset(cx + 22, cy), Offset(cx, cy + 22), Offset(cx - 22, cy)], brush: PdfSolidBrush(PdfColor(218, 165, 32)));
          page.graphics.drawPolygon(<Offset>[Offset(cx, cy - 18), Offset(cx + 18, cy), Offset(cx, cy + 18), Offset(cx - 18, cy)], brush: PdfSolidBrush(PdfColor(15, 82, 186)));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(255, 255, 255)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(cx - 18, cy - 18, 36, 36));

        } else if (format == 'star_gold') {
          double cx = offset.dx + 15; double cy = offset.dy + 10;
          page.graphics.drawPolygon(<Offset>[Offset(cx, cy - 20), Offset(cx + 6, cy - 6), Offset(cx + 20, cy - 6), Offset(cx + 9, cy + 4), Offset(cx + 13, cy + 18), Offset(cx, cy + 9), Offset(cx - 13, cy + 18), Offset(cx - 9, cy + 4), Offset(cx - 20, cy - 6), Offset(cx - 6, cy - 6)], brush: PdfSolidBrush(PdfColor(255, 215, 0)), pen: PdfPen(PdfColor(218, 165, 32), width: 1.5));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(0, 0, 0)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(cx - 15, cy - 10, 30, 30));

        } else if (format == 'minimal_chic') {
          double w = 38; double h = 24; double cx = offset.dx; double cy = offset.dy;
          page.graphics.drawEllipse(Rect.fromLTWH(cx, cy, h, h), brush: PdfSolidBrush(PdfColor(20, 20, 20)));
          page.graphics.drawEllipse(Rect.fromLTWH(cx + w - h, cy, h, h), brush: PdfSolidBrush(PdfColor(20, 20, 20)));
          page.graphics.drawRectangle(bounds: Rect.fromLTWH(cx + h/2, cy, w - h, h), brush: PdfSolidBrush(PdfColor(20, 20, 20)));
          final PdfTextElement text = PdfTextElement(text: "${i + 1}", font: PdfStandardFont(PdfFontFamily.helvetica, 12, style: PdfFontStyle.bold), brush: PdfSolidBrush(PdfColor(255, 255, 255)));
          text.stringFormat = _centerFormat;
          text.draw(page: page, bounds: Rect.fromLTWH(cx, cy, w, h));
        
        } else {
          String text = (format == 'simple') ? "${i + 1}" : (format == 'prefix') ? "Page ${i + 1}" : "Page ${i + 1} / ${document.pages.count}";
          page.graphics.drawString(text, PdfStandardFont(PdfFontFamily.helvetica, 12), brush: PdfBrushes.black, bounds: Rect.fromLTWH(offset.dx, offset.dy, 150, 20));
        }
      }

      final Directory appDocDir = await getApplicationDocumentsDirectory();
      final String fileName = 'Numbered_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final String outputPath = p.join(appDocDir.path, fileName);
      await File(outputPath).writeAsBytes(await document.save());
      document.dispose();
      await DatabaseHelper.instance.insertHistory(HistoryItem(title: fileName, path: outputPath, operation: 'Numérotation ($format, $position)', date: DateTime.now()));
      return outputPath;
    } catch (e) {
      debugPrint('Erreur : $e');
      return null;
    }
  }
}

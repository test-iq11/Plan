import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'daily_sheet.dart';
import 'paper_layout.dart';
import 'plans.dart';

class PlanPdf {
  static final fullA4 = PdfPageFormat(PdfPageFormat.a4.width, PdfPageFormat.a4.height);

  static Future<Uint8List> daily(List<DailySheet> sheets, {PaperMargins? margins}) => _make(
    'الخطة اليومية لمادة الرياضيات',
    [for (final sheet in sheets) ...PaperLayout.daily(sheet, margins: margins)],
  );

  static Future<Uint8List> annual(
    AnnualPlan plan, PaperStyle style, {PaperMargins margins = noPaperMargins},
  ) => _make('الخطة السنوية لمادة الرياضيات', PaperLayout.annual(plan, style, margins: margins));

  static Future<Uint8List> _make(String title, List<PlanPaper> pages) async {
    final document = pw.Document(title: title);
    for (final paper in pages) {
      // Flutter shapes Arabic and mixed-direction expressions once for screen and print.
      final image = await paper.rasterize();
      late pw.MemoryImage artwork;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('Could not encode the paper artwork');
        artwork = pw.MemoryImage(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      } finally {
        image.dispose();
      }
      document.addPage(pw.Page(
        pageFormat: fullA4,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(artwork, width: fullA4.width, height: fullA4.height, fit: pw.BoxFit.fill),
      ));
    }
    return document.save();
  }
}

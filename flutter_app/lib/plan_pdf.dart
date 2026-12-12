import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'daily_sheet.dart';
import 'paper_layout.dart';
import 'plans.dart';

typedef PaperProgress = void Function(int ready, int total);

class PlanPdf {
  static const documents = MethodChannel('iq.school.khattati.plan/documents');
  static final fullA4 = PdfPageFormat(PdfPageFormat.a4.width, PdfPageFormat.a4.height);

  static Future<Uint8List> daily(List<DailySheet> sheets, {PaperMargins? margins}) => _make(
    'الخطة اليومية لمادة الرياضيات',
    [for (final sheet in sheets) ...PaperLayout.daily(sheet, margins: margins)],
  );

  static Future<Uint8List> annual(
    AnnualPlan plan,
    PaperStyle style, {
    PaperMargins margins = noPaperMargins,
  }) => _make('الخطة السنوية لمادة الرياضيات', PaperLayout.annual(plan, style, margins: margins));

  static Future<Uint8List> dailyCollection(
    DailySettings settings,
    Catalog catalog, {
    PaperProgress? onProgress,
  }) => _make(
    'الخطة اليومية لمادة الرياضيات',
    [for (final sheet in DailySheet.build(settings, catalog, allTopics: true)) ...PaperLayout.daily(sheet)],
    compact: true,
    onProgress: onProgress,
  );

  static Future<bool> saveFile(Uint8List bytes, String name) async =>
      await documents.invokeMethod<bool>('savePdf', {'bytes': bytes, 'name': name}) ?? false;

  static Future<Uint8List> _make(
    String title,
    List<PlanPaper> pages, {
    bool compact = false,
    PaperProgress? onProgress,
  }) async {
    final document = pw.Document(title: title);
    onProgress?.call(0, pages.length);
    for (final (index, paper) in pages.indexed) {
      // Flutter shapes Arabic and mixed-direction expressions once for screen and print.
      final image = await paper.rasterize(scale: compact ? 2.75 : 3.5);
      late pw.MemoryImage artwork;
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('Could not encode the paper artwork');
        final png = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        artwork = pw.MemoryImage(compact ? await _compressedPage(png) : png);
      } finally {
        image.dispose();
      }
      document.addPage(
        pw.Page(
          pageFormat: fullA4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(artwork, width: fullA4.width, height: fullA4.height, fit: pw.BoxFit.fill),
        ),
      );
      onProgress?.call(index + 1, pages.length);
    }
    return document.save();
  }

  static Future<Uint8List> _compressedPage(Uint8List png) async {
    try {
      return await documents.invokeMethod<Uint8List>('encodePage', png) ?? png;
    } on MissingPluginException {
      // The Android host supplies bounded-memory JPEG encoding for course exports.
      return png;
    }
  }
}

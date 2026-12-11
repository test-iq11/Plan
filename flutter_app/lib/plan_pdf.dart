import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'daily_sheet.dart';
import 'paper_art.dart';
import 'plans.dart';

class PlanPdf {
  static Future<pw.ThemeData>? _fonts;
  static Future<pw.ThemeData> _loadFonts() async {
    final faces = await Future.wait([
      rootBundle.load('assets/NotoSansArabic-Regular.ttf'),
      rootBundle.load('assets/NotoSansArabic-Bold.ttf'),
    ]);
    return pw.ThemeData.withFont(base: pw.Font.ttf(faces[0]), bold: pw.Font.ttf(faces[1]));
  }

  static pw.Widget _text(String text, {double size = 9, bool bold = false, PdfColor? color}) =>
    pw.Text(text, textAlign: pw.TextAlign.right, style: pw.TextStyle(
      fontSize: size, color: color, fontWeight: bold ? pw.FontWeight.bold : null,
      lineSpacing: 2.1,
    ));

  static pw.Widget _title(String title, String subtitle, PdfColor color) => pw.Container(
    width: double.infinity,
    color: color,
    padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
      _text(subtitle, size: 8, color: PdfColors.white),
      _text(title, size: 15, bold: true, color: PdfColors.white),
    ]),
  );

  static pw.Widget _entry(Entry value, PdfColor color, {PdfColor? fill}) => pw.Container(
    width: double.infinity,
    margin: const pw.EdgeInsets.only(bottom: 3),
    padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    color: fill,
    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
      _text(value.label, bold: true, color: color), _text(value.text),
    ]),
  );

  static pw.Widget _section(String title, String subtitle, PdfColor color) => pw.Container(
    width: double.infinity, margin: const pw.EdgeInsets.only(top: 5, bottom: 4),
    padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: color))),
    child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
      _text(title, size: 11, bold: true, color: color), _text(subtitle, size: 8, color: color),
    ]),
  );

  static pw.PageTheme _page(pw.ThemeData theme) => pw.PageTheme(
    pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(28),
    theme: theme, textDirection: pw.TextDirection.rtl,
  );

  static Future<Uint8List> daily(List<DailySheet> sheets) async {
    final font = await (_fonts ??= _loadFonts());
    final pdf = pw.Document(title: 'الخطة اليومية لمادة الرياضيات');
    for (final sheet in sheets) {
      final color = PdfColor.fromInt(sheet.style.color);
      pdf.addPage(pw.MultiPage(pageTheme: _page(font), build: (_) => [
        _title(sheet.lesson.title, 'الخطة اليومية لمادة الرياضيات · ${sheet.style.label}', color),
        pw.SizedBox(height: 6),
        pw.Wrap(alignment: pw.WrapAlignment.end, spacing: 13, runSpacing: 4, children: [
          for (final item in sheet.metadata) _text('${item.label}  ${item.text}', bold: true, color: color),
        ]),
        pw.SizedBox(height: 5),
        for (final item in sheet.foundations) _entry(item, color),
        _section('الحصة الأولى', sessionDate(sheet.settings.date), color),
        _entry(sheet.warm, color),
        _text('التدريس (الشرح والتفسير)', bold: true, color: color),
        for (final (i, item) in sheet.teaching.indexed)
          _entry(item, color, fill: i == 1 ? PdfColors.grey100 : null),
        _section('الحصة الثانية', sessionDate(sheet.settings.secondDate), color),
        _text('التدريب', bold: true, color: color),
        for (final item in sheet.practice) _entry(item, color),
      ]));
    }
    return pdf.save();
  }

  static Future<Uint8List> annual(AnnualPlan plan, PaperStyle style) async {
    final font = await (_fonts ??= _loadFonts());
    final art = pw.MemoryImage(await PaperArt.render(style));
    final main = PdfColor.fromInt(style.main);
    final deep = PdfColor.fromInt(style.deep);
    final fill = PdfColor.fromInt(style.fill);
    final light = PdfColor.fromInt(style.light);
    final line = PdfColor.fromInt(style.line);
    final pdf = pw.Document(title: 'الخطة السنوية لمادة الرياضيات');
    pw.Widget cell(String text, {bool header = false, bool emph = false}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      child: _text(text, bold: header || emph, color: header ? PdfColors.white : deep),
    );
    pdf.addPage(pw.MultiPage(pageTheme: _page(font), footer: (context) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 8),
      child: _text('${number(context.pageNumber)} / ${number(context.pagesCount)}', size: 8, color: main),
    ), build: (_) => [
      pw.Image(art, width: 540, height: 55, fit: pw.BoxFit.fill),
      _title('الخطة السنوية لمادة الرياضيات', gradeName(plan.grade), main),
      pw.SizedBox(height: 9),
      _text('${style.name}  ·  ${plan.sample ? 'مثال بتواريخ افتراضية' : 'العام الدراسي'}', bold: true, color: main),
      _text('بداية الدوام ${fullDate(plan.start)}  ·  نهاية الدوام ${fullDate(plan.end)}'),
      _text('${number(plan.count)} موضوعًا موزّعة على ${number(plan.available)} يومًا متاحًا للتدريس'),
      pw.SizedBox(height: 10),
      pw.Table(
        border: pw.TableBorder.all(color: line, width: .55),
        columnWidths: const {0: pw.FlexColumnWidth(3.4), 1: pw.FlexColumnWidth(1.2), 2: pw.FlexColumnWidth(1)},
        children: [
          pw.TableRow(repeat: true, decoration: pw.BoxDecoration(color: main), children: [
            for (final title in ['فقرات الخطة', 'الأسبوع', 'الشهر'])
              pw.Directionality(textDirection: pw.TextDirection.rtl, child: cell(title, header: true)),
          ]),
          for (final month in plan.months.entries)
            for (final (i, week) in month.value.indexed)
              pw.TableRow(decoration: pw.BoxDecoration(color: i == 0 ? fill : light), children: [
                for (final (c, value) in [
                  [
                    for (final item in week.items) '${item.lesson.title} · ${item.lesson.chapterName} · ${shortDate(item.date)}',
                    ...week.breaks,
                    if (week.items.isEmpty && week.breaks.isEmpty) week.emptyLabel,
                  ].join('\n'),
                  'الأسبوع ${grades[i]}\n${week.range}',
                  '${months[month.key.month - 1]} ${number(month.key.year)}',
                ].indexed)
                  pw.Directionality(textDirection: pw.TextDirection.rtl, child: cell(value, emph: c > 0)),
              ]),
        ],
      ),
    ]));
    return pdf.save();
  }
}

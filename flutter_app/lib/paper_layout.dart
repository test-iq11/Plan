import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'daily_sheet.dart';
import 'paper_art.dart';
import 'plans.dart';

const a4 = Size(595.28, 841.89);
const paperFontFallback = ['KhattatiRoboto', 'KhattatiSymbols'];
const _ink = Color(0xff222321);
const _rules = Color(0xffb6b9b3);
const _light = Color(0xffedf0ec);
const _green = Color(0xff24663e);
const _greenTint = Color(0xffe4f1df);
const _red = Color(0xff9b392f);
const _bottom = 18.0;

typedef _Draw = void Function(Canvas canvas, double y);
typedef _Cell = ({String text, double width, Color background, bool bold});

class _Band {
  const _Band(this.height, this.draw);
  final double height;
  final _Draw draw;
}


const _pointsPerMillimeter = 72.0 / 25.4;

class _PaperArea {
  _PaperArea(PaperMargins margins) : bounds = Rect.fromLTRB(
    margins.left * _pointsPerMillimeter,
    margins.top * _pointsPerMillimeter,
    a4.width - margins.right * _pointsPerMillimeter,
    a4.height - margins.bottom * _pointsPerMillimeter,
  );

  final Rect bounds;
  double get scale => bounds.width / a4.width;
  double get layoutHeight => bounds.height / scale;
}

class PlanPaper {
  const PlanPaper._(this.title, this._bands, this.page, this.accent, this._area);
  final String title;
  final List<_Band> _bands;
  final int page;
  final Color accent;
  final _PaperArea _area;
  Rect get contentBounds => _area.bounds;

  void draw(Canvas canvas) {
    canvas.save();
    canvas.clipRect(Offset.zero & a4);
    canvas.drawColor(Colors.white, BlendMode.src);
    canvas.translate(_area.bounds.left, _area.bounds.top);
    canvas.scale(_area.scale);
    final height = _area.layoutHeight;
    canvas.clipRect(Rect.fromLTWH(0, 0, a4.width, height));
    var y = 0.0;
    for (final band in _bands) {
      band.draw(canvas, y);
      y += band.height;
    }
    _fill(canvas, Rect.fromLTWH(0, height - 3, a4.width, 3), accent);
    _paintText(canvas, number(page), 11, height - 15, a4.width - 22, size: 8, color: accent);
    canvas.restore();
  }

  Future<ui.Image> rasterize({double scale = 3.5}) async {
    final recorder = ui.PictureRecorder();
    final width = (a4.width * scale).round();
    final height = (a4.height * scale).round();
    final canvas = Canvas(recorder)..scale(width / a4.width, height / a4.height);
    draw(canvas);
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }
}

class PaperPainter extends CustomPainter {
  const PaperPainter(this.paper);
  final PlanPaper paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / a4.width, size.height / a4.height);
    paper.draw(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperPainter oldDelegate) => paper != oldDelegate.paper;
}

class PaperLayout {
  static List<PlanPaper> daily(DailySheet sheet, {PaperMargins? margins}) {
    final area = _PaperArea(margins ?? sheet.settings.margins);
    final color = Color(sheet.style.color);
    final data = sheet.metadata.where((e) => !['الصف', 'الفصل', 'الدرس', 'الشعبة'].contains(e.label));
    final title = _dailyTitle(sheet, data.map((e) => '${e.label}  ${e.text}').join('     '), color);
    final foundations = [
      _pair(sheet.foundations[0], sheet.foundations[2]),
      _pair(sheet.foundations[1], sheet.foundations[3]),
    ];
    List<_Band> layout({required bool compact}) {
      _Band section(String value) => _section(value, compact: compact);
      _Band step(Entry item, {bool label = true, bool example = false, Color ink = _red}) =>
          _step(item, label: label, example: example, color: ink, compact: compact);
      return [
        _combine([_session(sheet, second: false), ...foundations]),
        _combine([section('١   التهيئة'), step(sheet.warm, label: false)]),
        _combine([section('٢   التدريس (الشرح والتفسير)'), step(sheet.teaching.first)]),
        for (final (i, item) in sheet.teaching.skip(1).indexed)
          step(item, example: i == 0, ink: color),
        _combine([_session(sheet, second: true), section('٣   التدريب'), step(sheet.practice.first)]),
        for (final item in sheet.practice.skip(1).take(3)) step(item),
        _combine([section('٤   التقويم'), step(sheet.practice[4], label: false)]),
        _combine([section('٥   التوسعة'), step(sheet.practice[5], label: false)]),
      ];
    }
    final normal = layout(compact: false);
    final fits = normal.fold(title.height, (height, band) => height + band.height) <= area.layoutHeight - _bottom;
    final bands = fits ? normal : layout(compact: true);
    return _pages(
      sheet.lesson.title, bands, title, _dailyTitle(sheet, '', color, continued: true), color, area,
    );
  }

  static List<PlanPaper> annual(AnnualPlan plan, PaperStyle style, {PaperMargins margins = noPaperMargins}) {
    final area = _PaperArea(margins);
    final title = _annualTitle(plan, style, full: true);
    final next = _annualTitle(plan, style, full: false);
    final theme = Color(style.main);
    final result = <PlanPaper>[];
    var bands = <_Band>[title];
    var height = title.height;
    void finish() {
      result.add(PlanPaper._('الخطة السنوية', bands, result.length + 1, theme, area));
      bands = [next];
      height = next.height;
    }

    for (final month in plan.months.entries) {
      final caption = '${months[month.key.month - 1]} ${number(month.key.year)}';
      for (final (i, week) in month.value.indexed) {
        var row = _week(caption, week, i, style, labelMonth: i == 0 || bands.length == 1);
        if (height + row.height > area.layoutHeight - _bottom) {
          finish();
          row = _week(caption, week, i, style, labelMonth: true);
        }
        bands.add(row);
        height += row.height;
      }
    }
    result.add(PlanPaper._('الخطة السنوية', bands, result.length + 1, theme, area));
    return result;
  }

  static PlanPaper annualSample(PaperStyle style) {
    final cover = _annualCover('الصف الرابع الابتدائي', style);
    final header = _annualColumns(style);
    final bands = <_Band>[cover, header];
    const themes = ['الأنماط والأعداد', 'القيمة المنزلية', 'جمع الأعداد وطرحها', 'ترتيب الأعداد'];
    for (var i = 0; i < 15; i++) {
      final shade = Color(i.isEven ? style.light : 0xffffffff);
      bands.add(_grid([
        _cell(i % 5 == 0 ? ['تشرين الأول', 'تشرين الثاني', 'كانون الأول'][i ~/ 5] : '',
          101, Color(style.fill), bold: true),
        _cell('الأسبوع ${grades[i % 5]}', 117, shade, bold: true),
        _cell(themes[i % themes.length], a4.width - 218, shade),
      ], line: Color(style.line), minimum: 45));
    }
    return PlanPaper._(style.name, bands, 1, Color(style.main), _PaperArea(noPaperMargins));
  }
}

List<PlanPaper> _pages(
  String title, List<_Band> source, _Band first, _Band next, Color accent, _PaperArea area,
) {
  final pages = <PlanPaper>[];
  var current = <_Band>[first];
  var y = first.height;
  for (final band in source) {
    if (y + band.height > area.layoutHeight - _bottom && current.length > 1) {
      pages.add(PlanPaper._(title, current, pages.length + 1, accent, area));
      current = [next];
      y = next.height;
    }
    current.add(band);
    y += band.height;
  }
  pages.add(PlanPaper._(title, current, pages.length + 1, accent, area));
  return pages;
}

_Band _combine(List<_Band> bands) => _Band(bands.fold(0.0, (h, b) => h + b.height), (canvas, y) {
  for (final band in bands) {
    band.draw(canvas, y);
    y += band.height;
  }
});

_Band _dailyTitle(DailySheet sheet, String metadata, Color accent, {bool continued = false}) {
  const top = 'الخطة اليومية لمادة الرياضيات';
  final subject = 'موضوع الدرس  /  ${sheet.lesson.title}';
  final titleHeight = _height(subject, a4.width - 24, size: 15, bold: true);
  final details = [sheet.style.label, sheet.lesson.chapterName, if (metadata.isNotEmpty) metadata].join('     ');
  final detailHeight = _height(details, a4.width - 24, size: 8.8, bold: false);
  return _Band(29 + titleHeight + detailHeight, (canvas, y) {
    _fill(canvas, Rect.fromLTWH(0, y, a4.width, 3), accent);
    _paintText(canvas, continued ? '$top  /  تابع' : top, 12, y + 8, a4.width - 24,
      size: 12, bold: true, align: TextAlign.center);
    _paintText(canvas, subject, 12, y + 25, a4.width - 24, size: 15,
      bold: true, color: _red, align: TextAlign.center);
    _paintText(canvas, details, 12, y + 26 + titleHeight, a4.width - 24, size: 8.8,
      color: accent, align: TextAlign.center);
  });
}

_Band _session(DailySheet sheet, {required bool second}) {
  final stamp = second ? sheet.settings.secondDate : sheet.settings.date;
  final widths = [82.0, 108.0, 144.0, 167.0, a4.width - 501];
  final chapter = '${number(sheet.lesson.chapter)}  /  ${sheet.lesson.index == 0 ? sheet.lesson.kind : number(sheet.lesson.index)}';
  final details = [
    stamp == null ? 'ــــــــــ' : weekdays[stamp.weekday % 7],
    stamp == null ? 'ـــ / ـــ / ــــ' : fullDate(stamp),
    '${gradeName(sheet.lesson.grade)}  /  ${sheet.settings.group.isEmpty ? 'ــــ' : sheet.settings.group}',
    chapter,
    second ? 'الحصة الثانية' : 'الحصة الأولى',
  ];
  const labels = ['اليوم', 'التاريخ', 'الصف / الشعبة', 'الفصل / الدرس', 'الحصة'];
  return _combine([
    _grid([for (var i = 0; i < labels.length; i++) _cell(labels[i], widths[i], _light, bold: true)]),
    _grid([for (var i = 0; i < details.length; i++) _cell(details[i], widths[i], Colors.white, bold: i == 4)],
        color: _red),
  ]);
}

_Band _pair(Entry start, Entry end) => _grid([
  for (final item in [start, end])
    _cell('${item.label}  /  ${item.text}', a4.width / 2, _light),
]);

_Band _section(String title, {required bool compact}) {
  final width = _measure(title, a4.width - 22, size: 10.7, bold: true);
  final offset = compact ? 1.0 : 4.0;
  return _Band(compact ? 21 : 25, (canvas, y) {
    final fill = width + 22;
    _fill(canvas, Rect.fromLTWH(a4.width - fill, y + offset, fill, 19), _greenTint);
    _fill(canvas, Rect.fromLTWH(a4.width - 3, y + offset, 3, 19), _green);
    _paintText(canvas, title, a4.width - fill + 6, y + offset + 1, fill - 15,
      size: 10.7, bold: true, color: _green);
  });
}

_Band _step(Entry item, {required bool compact, bool label = true, bool example = false, Color color = _red}) {
  final size = compact ? 9.7 : 10.4;
  final padding = compact ? 2.0 : 3.0;
  final labelWidth = label ? 108.0 : 0.0;
  final valueWidth = a4.width - 22 - labelWidth;
  final titleHeight = label ? _height(item.label, labelWidth - 7, size: size, bold: true) : 0.0;
  final valueHeight = _height(item.text, valueWidth, size: size, bold: false);
  final h = (titleHeight > valueHeight ? titleHeight : valueHeight) + padding * 2;
  return _Band(h, (canvas, y) {
    if (example) {
      _fill(canvas, Rect.fromLTWH(0, y, a4.width, h), color.withValues(alpha: .075));
    }
    if (label) {
      _paintText(canvas, item.label, a4.width - labelWidth - 9, y + padding, labelWidth,
        size: size, bold: true, color: example ? color : _red);
    }
    _paintText(canvas, item.text, 11, y + padding, valueWidth, size: size);
    _rule(canvas, Offset(0, y + h), Offset(a4.width, y + h), _rules.withValues(alpha: .55));
  });
}

_Band _annualCover(String grade, PaperStyle style) => _Band(106, (canvas, y) {
  canvas.save();
  canvas.translate(0, y);
  canvas.clipRect(Rect.fromLTWH(0, 0, a4.width, 39));
  PaperArt(style).paint(canvas, Size(a4.width, 39));
  canvas.restore();
  _fill(canvas, Rect.fromLTWH(0, y + 39, a4.width, 65), Color(style.light));
  _fill(canvas, Rect.fromLTWH(0, y + 104, a4.width, 2), Color(style.accent));
  _paintText(canvas, 'الخطة السنوية لمادة الرياضيات', 11, y + 46, a4.width - 22,
    size: 16, bold: true, color: Color(style.deep), align: TextAlign.center);
  _paintText(canvas, grade, 11, y + 71, a4.width - 22, size: 11,
    bold: true, color: Color(style.main), align: TextAlign.center);
});

_Band _annualTitle(AnnualPlan plan, PaperStyle style, {required bool full}) => _combine([
  if (full) _annualCover(gradeName(plan.grade), style),
  if (!full) _grid([_cell('الخطة السنوية لمادة الرياضيات  /  ${gradeName(plan.grade)}',
    a4.width, Color(style.light), bold: true)], line: Color(style.line)),
  if (full) _grid([
    _cell('بداية الدوام  /  ${fullDate(plan.start)}', a4.width / 2, Colors.white, bold: true),
    _cell('نهاية الدوام  /  ${fullDate(plan.end)}', a4.width / 2, Colors.white, bold: true),
  ], line: Color(style.line)),
  if (full) _grid([_cell(
    '${number(plan.count)} موضوعًا على ${number(plan.available)} يومًا متاحًا${plan.sample ? '   /   مثال بتواريخ افتراضية' : ''}',
    a4.width, Color(style.light),
  )], line: Color(style.line)),
  _annualColumns(style),
]);

_Band _annualColumns(PaperStyle style) => _grid([
  _cell('الشهر', 101, Color(style.main), bold: true),
  _cell('الأسبوع', 117, Color(style.main), bold: true),
  _cell('فقرات الخطة', a4.width - 218, Color(style.main), bold: true),
], color: Colors.white, line: Color(style.main), minimum: 25);

_Band _week(String month, PlanWeek week, int index, PaperStyle style, {required bool labelMonth}) {
  final shading = index.isOdd ? Color(style.light) : Colors.white;
  final detail = [
    for (final entry in week.items)
      '${entry.lesson.title}  /  ${entry.lesson.chapterName}  /  ${shortDate(entry.date)}',
    ...week.breaks,
    if (week.items.isEmpty && week.breaks.isEmpty) week.emptyLabel,
  ].join('\n');
  return _grid([
    _cell(labelMonth ? month : '', 101, Color(style.fill), bold: true),
    _cell('الأسبوع ${grades[index]}\n${week.range}', 117, shading, bold: true),
    _cell(detail, a4.width - 218, shading),
  ], color: Color(style.deep), line: labelMonth ? Color(style.accent) : Color(style.line), minimum: 30);
}

_Cell _cell(String text, double width, Color background, {bool bold = false}) =>
    (text: text, width: width, background: background, bold: bold);

_Band _grid(List<_Cell> cells, {Color color = _ink, Color line = _rules, double minimum = 18}) {
  const padding = 6.0;
  const font = 9.7;
  var height = minimum;
  for (final cell in cells) {
    final h = _height(cell.text, cell.width - 2 * padding, size: font, bold: cell.bold) + 7;
    if (h > height) height = h;
  }
  return _Band(height, (canvas, y) {
    var x = a4.width;
    for (final cell in cells) {
      x -= cell.width;
      final box = Rect.fromLTWH(x, y, cell.width, height);
      _fill(canvas, box, cell.background);
      canvas.drawRect(box, Paint()..color = line..strokeWidth = .5..style = PaintingStyle.stroke);
      _paintText(canvas, cell.text, x + padding, y + 3, cell.width - 2 * padding,
        size: font, color: color, bold: cell.bold);
    }
  });
}

TextPainter _text(String text, double size, bool bold, Color color, TextAlign align) => TextPainter(
  text: TextSpan(
    text: text.replaceAllMapped(RegExp('\u2066([^\u2069]*)\u2069'), (match) =>
      '\u2066\u202d${match[1]}\u202c\u2069'),
    style: TextStyle(
      fontFamily: 'NotoArabic',
      fontFamilyFallback: paperFontFallback,
      fontSize: size,
      height: 1.32,
      color: color,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
    ),
  ),
  textDirection: TextDirection.rtl,
  textAlign: align,
  textScaler: TextScaler.noScaling,
  locale: const Locale('ar', 'IQ'),
);

double _height(String text, double width, {required double size, required bool bold}) {
  final painter = _text(text, size, bold, _ink, TextAlign.right)..layout(maxWidth: width);
  final height = painter.height;
  painter.dispose();
  return height;
}

double _measure(String text, double width, {required double size, required bool bold}) {
  final painter = _text(text, size, bold, _ink, TextAlign.right)..layout(maxWidth: width);
  final measured = painter.width;
  painter.dispose();
  return measured;
}

void _paintText(Canvas canvas, String text, double x, double y, double width, {
  required double size, bool bold = false, Color color = _ink, TextAlign align = TextAlign.right,
}) {
  final painter = _text(text, size, bold, color, align)..layout(minWidth: width, maxWidth: width);
  painter.paint(canvas, Offset(x, y));
  painter.dispose();
}

void _fill(Canvas canvas, Rect box, Color color) => canvas.drawRect(box, Paint()..color = color);
void _rule(Canvas canvas, Offset one, Offset two, Color color) =>
    canvas.drawLine(one, two, Paint()..color = color..strokeWidth = .5);

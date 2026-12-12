import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'daily_sheet.dart';
import 'paper_art.dart';
import 'illustrations.dart';
import 'plans.dart';

const a4 = Size(595.28, 841.89);
const paperFontFallback = ['KhattatiRoboto', 'KhattatiSymbols'];
const _ink = Color(0xff222321);
const _rules = Color(0xffb6b9b3);
// The two full-width ornaments share one 794 × 184 strip at 3x resolution.
// Reserve separate space for the header and footer on every continuation page.
const _headerHeight = 86.0;
const _footerHeight = 52.5;
double _bottom(PaperStyle style) => style.fullWidth ? _footerHeight + 3 : 24.0;

typedef _Draw = void Function(Canvas canvas, double y);
typedef _Cell = ({String text, double width, Color background, bool bold});

class _Band {
  const _Band(this.height, this.draw, {this.figure});
  final ({String asset, Rect box})? figure;
  final double height;
  final _Draw draw;
}

const _pointsPerMillimeter = 72.0 / 25.4;

class _PaperArea {
  _PaperArea(PaperMargins margins)
    : bounds = Rect.fromLTRB(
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
  const PlanPaper._(this.title, this._bands, this.page, this.style, this._area);
  final String title;
  final List<_Band> _bands;
  final int page;
  final PaperStyle style;
  Color get accent => Color(style.main);
  final _PaperArea _area;
  Rect get contentBounds => _area.bounds;

  String? get figureAsset => _bands.map((b) => b.figure?.asset).nonNulls.firstOrNull;

  void draw(Canvas canvas, {ui.Image? ornament, ui.Image? figure}) {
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
      final target = band.figure;
      if (target != null && figure != null) {
        canvas.drawImageRect(
          figure,
          Rect.fromLTWH(0, 0, figure.width.toDouble(), figure.height.toDouble()),
          target.box.shift(Offset(0, y)),
          Paint()..filterQuality = FilterQuality.medium,
        );
      }
      y += band.height;
    }
    if (style.fullWidth) {
      if (ornament != null) {
        final w = ornament.width.toDouble(), h = ornament.height.toDouble();
        final split = h * 114 / 184;
        final paint = Paint()..filterQuality = FilterQuality.medium;
        canvas.drawImageRect(
          ornament,
          Rect.fromLTRB(0, 0, w, split),
          Rect.fromLTWH(0, 0, a4.width, _headerHeight),
          paint,
        );
        canvas.drawImageRect(
          ornament,
          Rect.fromLTRB(0, split, w, h),
          Rect.fromLTWH(0, height - _footerHeight, a4.width, _footerHeight),
          paint,
        );
      }
    } else if (style.motif.illustrated) {
      Illustration(style).footer(canvas, a4.width, height);
    } else {
      _fill(canvas, Rect.fromLTWH(0, height - 3, a4.width, 3), accent);
    }
    _paintText(
      canvas,
      number(page),
      11,
      height - (style.fullWidth ? 25 : 15),
      a4.width - 22,
      size: style.fullWidth ? 9 : 8,
      bold: style.fullWidth,
      color: ornament == null ? accent : Colors.white,
      align: TextAlign.center,
    );
    canvas.restore();
  }

  Future<ui.Image> rasterize({double scale = 3.5}) async {
    final recorder = ui.PictureRecorder();
    final width = (a4.width * scale).round();
    final height = (a4.height * scale).round();
    final canvas = Canvas(recorder)..scale(width / a4.width, height / a4.height);
    final artwork = style.fullWidth ? await loadOrnament(style) : null;
    ImageInfo? question;
    try {
      if (figureAsset case final asset?) question = await _loadFrame(figureStream(asset));
      draw(canvas, ornament: artwork?.image, figure: question?.image);
    } finally {
      question?.dispose();
      artwork?.dispose();
    }
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }
}

// Flutter's image cache shares decoded strips between pages in a course PDF.
// Each listener owns one ImageInfo handle and releases it after use.
ImageStream ornamentStream(PaperStyle style, {bool print = false}) => ResizeImage.resizeIfNeeded(
  print ? null : 1191,
  null,
  AssetImage(style.artwork),
).resolve(ImageConfiguration.empty);

ImageStream figureStream(String asset) => AssetImage(asset).resolve(ImageConfiguration.empty);

Future<ImageInfo> loadOrnament(PaperStyle style) => _loadFrame(ornamentStream(style, print: true));

Future<ImageInfo> _loadFrame(ImageStream stream) {
  final result = Completer<ImageInfo>();
  late ImageStreamListener listener;
  listener = ImageStreamListener(
    (info, _) {
      stream.removeListener(listener);
      result.complete(info);
    },
    onError: (Object error, StackTrace? trace) {
      stream.removeListener(listener);
      result.completeError(error, trace);
    },
  );
  stream.addListener(listener);
  return result.future;
}

class PaperPainter extends CustomPainter {
  const PaperPainter(this.paper, [this.ornament, this.figure]);
  final ui.Image? ornament, figure;
  final PlanPaper paper;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / a4.width, size.height / a4.height);
    paper.draw(canvas, ornament: ornament, figure: figure);
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperPainter oldDelegate) =>
      paper != oldDelegate.paper || ornament != oldDelegate.ornament || figure != oldDelegate.figure;
}

class PaperLayout {
  static List<PlanPaper> daily(DailySheet sheet, {PaperMargins? margins, PaperStyle? paper}) {
    final area = _PaperArea(margins ?? sheet.settings.margins);
    final style = paper ?? sheet.settings.paper;
    final color = Color(style.main);
    final data = sheet.metadata.where((e) => !['الصف', 'الفصل', 'الدرس', 'الشعبة'].contains(e.label));
    final title = _dailyTitle(sheet, data.map((e) => '${e.label}  ${e.text}').join('     '), style);
    final foundations = [
      _pair(sheet.foundations[0], sheet.foundations[2], style),
      _pair(sheet.foundations[1], sheet.foundations[3], style),
    ];
    List<_Band> layout({required bool compact}) {
      _Band section(String value) => _section(value, style, compact: compact);
      _Band step(Entry item, {bool label = true, bool example = false}) =>
          _step(item, label: label, example: example, color: color, compact: compact);
      return [
        _combine([_session(sheet, style, second: false), ...foundations]),
        _combine([
          section('١   التهيئة'),
          step(sheet.warm, label: false),
          for (final example in sheet.examples) step(example, example: true),
        ]),
        _combine([
          section('٢   التدريس (الشرح والتفسير)'),
          step(sheet.teaching.first),
          step(sheet.teaching[1], example: true),
        ]),
        for (final item in sheet.teaching.skip(2)) step(item),
        _combine([_session(sheet, style, second: true), section('٣   التدريب'), step(sheet.practice.first)]),
        for (final item in sheet.practice.skip(1).take(3)) step(item),
        _combine([section('٤   التقويم'), step(sheet.practice[4], label: false)]),
        _combine([section('٥   التوسعة'), step(sheet.practice[5], label: false)]),
      ];
    }

    final normal = layout(compact: false);
    final fits =
        normal.fold(title.height, (height, band) => height + band.height) <=
        area.layoutHeight - _bottom(style);
    final bands = fits ? normal : layout(compact: true);
    return _pages(
      sheet.lesson.title,
      bands,
      title,
      _dailyTitle(sheet, '', style, continued: true),
      style,
      area,
    );
  }

  static List<PlanPaper> annual(
    AnnualPlan plan,
    PaperStyle style, {
    PaperMargins margins = noPaperMargins,
    bool firstOnly = false,
  }) {
    final area = _PaperArea(margins);
    final title = _annualTitle(plan, style, full: true);
    final next = _annualTitle(plan, style, full: false);

    final result = <PlanPaper>[];
    var bands = <_Band>[title];
    var height = title.height;
    void finish() {
      result.add(PlanPaper._('الخطة السنوية', bands, result.length + 1, style, area));
      bands = [next];
      height = next.height;
    }

    for (final month in plan.months.entries) {
      final caption = '${months[month.key.month - 1]} ${number(month.key.year)}';
      for (final (i, week) in month.value.indexed) {
        var row = _week(caption, week, i, style, labelMonth: i == 0 || bands.length == 1);
        if (height + row.height > area.layoutHeight - _bottom(style)) {
          finish();
          if (firstOnly) return result;
          row = _week(caption, week, i, style, labelMonth: true);
        }
        bands.add(row);
        height += row.height;
      }
    }
    result.add(PlanPaper._('الخطة السنوية', bands, result.length + 1, style, area));
    return result;
  }

  static PlanPaper annualSample(PaperStyle style) {
    final cover = _annualCover('الصف الرابع الابتدائي', style);
    final header = _annualColumns(style);
    final bands = <_Band>[cover, header];
    const themes = ['الأنماط والأعداد', 'القيمة المنزلية', 'جمع الأعداد وطرحها', 'ترتيب الأعداد'];
    for (var i = 0; i < 15; i++) {
      final shade = Color(i.isEven ? style.light : 0xffffffff);
      bands.add(
        _grid(
          [
            _cell(
              i % 5 == 0 ? ['تشرين الأول', 'تشرين الثاني', 'كانون الأول'][i ~/ 5] : '',
              101,
              Color(style.fill),
              bold: true,
            ),
            _cell('الأسبوع ${grades[i % 5]}', 117, shade, bold: true),
            _cell(themes[i % themes.length], a4.width - 218, shade),
          ],
          line: Color(style.line),
          minimum: style.fullWidth ? 40 : 45,
        ),
      );
    }
    return PlanPaper._(style.name, bands, 1, style, _PaperArea(noPaperMargins));
  }
}

List<PlanPaper> _pages(
  String title,
  List<_Band> source,
  _Band first,
  _Band next,
  PaperStyle accent,
  _PaperArea area,
) {
  final pages = <PlanPaper>[];
  var current = <_Band>[first];
  var y = first.height;
  for (final band in source) {
    if (y + band.height > area.layoutHeight - _bottom(accent) && current.length > 1) {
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

_Band _dailyTitle(DailySheet sheet, String metadata, PaperStyle style, {bool continued = false}) {
  final accent = Color(style.main);
  const top = 'الخطة اليومية لمادة الرياضيات';
  final subject = 'موضوع الدرس  /  ${sheet.lesson.title}';
  final illustrated = style.motif.illustrated;
  final width = illustrated ? 345.0 : a4.width - 20;
  final inset = (a4.width - width) / 2;
  final titleHeight = _height(subject, width, size: 14, bold: true);
  final details = [
    sheet.style.label,
    sheet.lesson.chapterName,
    if (metadata.isNotEmpty) metadata,
  ].join('     ');
  final detailHeight = _height(details, a4.width - 24, size: 8.8, bold: false);
  final base = style.fullWidth
      ? _headerHeight
      : illustrated
      ? 0.0
      : 18.0;
  final headerHeight = base + 39 + titleHeight;
  return _Band(headerHeight + detailHeight + 7, (canvas, y) {
    canvas.save();
    canvas.translate(0, y);
    final art = illustrated ? headerHeight : base;
    canvas.clipRect(Rect.fromLTWH(0, 0, a4.width, art));
    if (!style.fullWidth) PaperArt(style).paint(canvas, Size(a4.width, art));
    canvas.restore();
    _paintText(
      canvas,
      continued ? '$top  /  تابع' : top,
      inset,
      y + base + 7,
      width,
      size: 13,
      bold: true,
      color: Color(style.deep),
      align: TextAlign.center,
    );
    _paintText(
      canvas,
      subject,
      inset,
      y + base + 28,
      width,
      size: 14,
      bold: true,
      color: accent,
      align: TextAlign.center,
    );
    _paintText(
      canvas,
      details,
      12,
      y + headerHeight + 1,
      a4.width - 24,
      size: 8.8,
      color: accent,
      align: TextAlign.center,
    );
  });
}

_Band _session(DailySheet sheet, PaperStyle style, {required bool second}) {
  final stamp = second ? sheet.settings.secondDate : sheet.settings.date;
  final widths = [82.0, 108.0, 144.0, 167.0, a4.width - 501];
  final chapter =
      '${number(sheet.lesson.chapter)}  /  ${sheet.lesson.index <= 0 ? sheet.lesson.kind : number(sheet.lesson.index)}';
  final details = [
    stamp == null ? '' : weekdays[stamp.weekday % 7],
    stamp == null ? '' : fullDate(stamp),
    '${gradeName(sheet.lesson.grade)}  /  ${sheet.settings.group.isEmpty ? 'ــــ' : sheet.settings.group}',
    chapter,
    second ? 'الحصة الثانية' : 'الحصة الأولى',
  ];
  const labels = ['اليوم', 'التاريخ', 'الصف / الشعبة', 'الفصل / الدرس', 'الحصة'];
  return _combine([
    _grid(
      [for (var i = 0; i < labels.length; i++) _cell(labels[i], widths[i], Color(style.fill), bold: true)],
      color: Color(style.deep),
      line: Color(style.line),
    ),
    _grid(
      [for (var i = 0; i < details.length; i++) _cell(details[i], widths[i], Colors.white, bold: i == 4)],
      color: Color(style.main),
      line: Color(style.line),
    ),
  ]);
}

_Band _pair(Entry start, Entry end, PaperStyle style) => _grid([
  for (final item in [start, end]) _cell('${item.label}  /  ${item.text}', a4.width / 2, Color(style.light)),
], line: Color(style.line));

_Band _section(String title, PaperStyle style, {required bool compact}) {
  final color = Color(style.main);
  final offset = compact ? 1.0 : 4.0;
  return _Band(compact ? 21 : 25, (canvas, y) {
    final v = y + offset;
    final bg = Path()
      ..moveTo(0, v + 18)
      ..quadraticBezierTo(90, v + 22, 170, v + 7)
      ..cubicTo(239, v - 5, 347, v + 2, 405, v + 1)
      ..lineTo(a4.width, v + 1)
      ..lineTo(a4.width, v + 19)
      ..lineTo(0, v + 19)
      ..close();
    canvas.drawPath(bg, Paint()..color = Color(style.fill));
    canvas.drawCircle(Offset(a4.width - 14, v + 10), 9, Paint()..color = color);
    _paintText(
      canvas,
      title[0],
      a4.width - 23,
      v + 3.3,
      18,
      size: 10,
      color: Colors.white,
      bold: true,
      align: TextAlign.center,
    );
    _paintText(
      canvas,
      title.substring(1).trim(),
      5,
      v + 2,
      a4.width - 34,
      size: 10.7,
      bold: true,
      color: color,
    );
  });
}

_Band _step(
  Entry item, {
  required bool compact,
  bool label = true,
  bool example = false,
  required Color color,
}) {
  final size = compact ? 9.8 : 11.5;
  final padding = compact ? 2.0 : 4.6;
  final labelWidth = label ? 108.0 : 0.0;
  final valueWidth = a4.width - 22 - labelWidth;
  final title = entryTitle(item);
  final titleHeight = label ? _height(title, labelWidth - 7, size: size, bold: true) : 0.0;
  final figure = item.figure;
  // Keep the book's original diagrams and inline symbols at the text baseline scale.
  final scale = size / 14;
  final valueHeight = figure == null
      ? _height(item.text, valueWidth, size: size, bold: false)
      : figure.height * scale;
  final h = (titleHeight > valueHeight ? titleHeight : valueHeight) + padding * 2;
  return _Band(
    h,
    (canvas, y) {
      if (example) {
        _fill(canvas, Rect.fromLTWH(0, y, a4.width, h), color.withValues(alpha: .075));
      }
      if (label) {
        _paintText(
          canvas,
          title,
          a4.width - labelWidth - 9,
          y + padding,
          labelWidth,
          size: size,
          bold: true,
          color: color,
        );
      }
      if (figure == null) _paintText(canvas, item.text, 11, y + padding, valueWidth, size: size);
      _rule(canvas, Offset(0, y + h), Offset(a4.width, y + h), _rules.withValues(alpha: .55));
    },
    figure: figure == null
        ? null
        : (
            asset: figure.asset,
            box: Rect.fromLTWH(
              11 + valueWidth - figure.width * scale,
              padding,
              figure.width * scale,
              valueHeight,
            ),
          ),
  );
}

_Band _annualCover(String grade, PaperStyle style) => style.fullWidth
    ? _Band(_headerHeight + 52, (canvas, y) {
        _paintText(
          canvas,
          'الخطة السنوية لمادة الرياضيات',
          11,
          y + _headerHeight + 3,
          a4.width - 22,
          size: 16,
          bold: true,
          color: Color(style.deep),
          align: TextAlign.center,
        );
        _paintText(
          canvas,
          grade,
          11,
          y + _headerHeight + 26,
          a4.width - 22,
          size: 13,
          bold: true,
          color: Color(style.main),
          align: TextAlign.center,
        );
      })
    : style.motif.illustrated
    ? _Band(81, (canvas, y) {
        canvas.save();
        canvas.translate(0, y);
        PaperArt(style).paint(canvas, Size(a4.width, 80));
        _paintText(
          canvas,
          'الخطة السنوية لمادة الرياضيات',
          123,
          14,
          a4.width - 246,
          size: 16,
          bold: true,
          color: Color(style.deep),
          align: TextAlign.center,
        );
        _paintText(
          canvas,
          grade,
          123,
          46,
          a4.width - 246,
          size: 12,
          bold: true,
          color: Color(style.main),
          align: TextAlign.center,
        );
        canvas.restore();
      })
    : _Band(106, (canvas, y) {
        canvas.save();
        canvas.translate(0, y);
        canvas.clipRect(Rect.fromLTWH(0, 0, a4.width, 39));
        PaperArt(style).paint(canvas, Size(a4.width, 39));
        canvas.restore();
        _fill(canvas, Rect.fromLTWH(0, y + 39, a4.width, 65), Color(style.light));
        _fill(canvas, Rect.fromLTWH(0, y + 104, a4.width, 2), Color(style.accent));
        _paintText(
          canvas,
          'الخطة السنوية لمادة الرياضيات',
          11,
          y + 46,
          a4.width - 22,
          size: 16,
          bold: true,
          color: Color(style.deep),
          align: TextAlign.center,
        );
        _paintText(
          canvas,
          grade,
          11,
          y + 71,
          a4.width - 22,
          size: 11,
          bold: true,
          color: Color(style.main),
          align: TextAlign.center,
        );
      });

_Band _annualTitle(AnnualPlan plan, PaperStyle style, {required bool full}) => _combine([
  if (full || style.motif.illustrated) _annualCover(gradeName(plan.grade), style),
  if (!full && !style.motif.illustrated)
    _grid([
      _cell(
        'الخطة السنوية لمادة الرياضيات  /  ${gradeName(plan.grade)}',
        a4.width,
        Color(style.light),
        bold: true,
      ),
    ], line: Color(style.line)),
  if (plan.teacher.isNotEmpty)
    _grid(
      [_cell('المعلّم   /   ${plan.teacher}', a4.width, Color(style.light), bold: true)],
      line: Color(style.line),
      color: Color(style.main),
    ),
  if (full)
    _grid([
      _cell('بداية الدوام  /  ${fullDate(plan.start)}', a4.width / 2, Colors.white, bold: true),
      _cell('نهاية الدوام  /  ${fullDate(plan.end)}', a4.width / 2, Colors.white, bold: true),
    ], line: Color(style.line)),
  if (full)
    _grid([
      _cell(
        '${number(plan.count)} موضوعًا على ${number(plan.available)} يومًا متاحًا${plan.sample ? '   /   مثال بتواريخ افتراضية' : ''}',
        a4.width,
        Color(style.light),
      ),
    ], line: Color(style.line)),
  _annualColumns(style),
]);

_Band _annualColumns(PaperStyle style) => _grid(
  [
    _cell('الشهر', 101, Color(style.main), bold: true),
    _cell('الأسبوع', 117, Color(style.main), bold: true),
    _cell('فقرات الخطة', a4.width - 218, Color(style.main), bold: true),
  ],
  color: Colors.white,
  line: Color(style.main),
  minimum: 25,
);

_Band _week(String month, PlanWeek week, int index, PaperStyle style, {required bool labelMonth}) {
  final shading = index.isOdd ? Color(style.light) : Colors.white;
  final detail = [
    for (final entry in week.items)
      '${entry.lesson.title}  /  ${entry.lesson.chapterName}  /  ${shortDate(entry.date)}',
    ...week.breaks,
    if (week.items.isEmpty && week.breaks.isEmpty) week.emptyLabel,
  ].join('\n');
  return _grid(
    [
      _cell(labelMonth ? month : '', 101, Color(style.fill), bold: true),
      _cell('الأسبوع ${grades[index]}\n${week.range}', 117, shading, bold: true),
      _cell(detail, a4.width - 218, shading),
    ],
    color: Color(style.deep),
    line: labelMonth ? Color(style.accent) : Color(style.line),
    minimum: 30,
  );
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
      canvas.drawRect(
        box,
        Paint()
          ..color = line
          ..strokeWidth = .5
          ..style = PaintingStyle.stroke,
      );
      _paintText(
        canvas,
        cell.text,
        x + padding,
        y + 3,
        cell.width - 2 * padding,
        size: font,
        color: color,
        bold: cell.bold,
      );
    }
  });
}

final _numericRun = RegExp(
  r'\u2066[^\u2069]*\u2069|\(?[+−]?[٠-٩0-9]+(?:[٫.][٠-٩0-9]+)?\)?(?: *[−+×÷=<>] *\(?[+−]?[٠-٩0-9]+(?:[٫.][٠-٩0-9]+)?\)?)+|[+−][٠-٩0-9]+',
);

TextPainter _text(String text, double size, bool bold, Color color, TextAlign align) => TextPainter(
  text: TextSpan(
    text: text
        .replaceAllMapped(_numericRun, (m) => m[0]!.startsWith('\u2066') ? m[0]! : '\u2066${m[0]}\u2069')
        .replaceAllMapped(
          RegExp('\u2066([^\u2069]*)\u2069'),
          (match) => '\u2066\u202d${match[1]}\u202c\u2069',
        ),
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

void _paintText(
  Canvas canvas,
  String text,
  double x,
  double y,
  double width, {
  required double size,
  bool bold = false,
  Color color = _ink,
  TextAlign align = TextAlign.right,
}) {
  final painter = _text(text, size, bold, color, align)..layout(minWidth: width, maxWidth: width);
  painter.paint(canvas, Offset(x, y));
  painter.dispose();
}

void _fill(Canvas canvas, Rect box, Color color) => canvas.drawRect(box, Paint()..color = color);
void _rule(Canvas canvas, Offset one, Offset two, Color color) => canvas.drawLine(
  one,
  two,
  Paint()
    ..color = color
    ..strokeWidth = .5,
);

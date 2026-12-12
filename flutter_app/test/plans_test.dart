import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:khattati/daily_sheet.dart';
import 'package:khattati/plan_pdf.dart';
import 'package:khattati/paper_layout.dart';
import 'package:khattati/plans.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late final Catalog catalog;
  setUpAll(() async {
    final fonts = FontLoader('NotoArabic')
      ..addFont(rootBundle.load('assets/NotoSansArabic-Regular.ttf'))
      ..addFont(rootBundle.load('assets/NotoSansArabic-Bold.ttf'));
    await fonts.load();
    final common = FontLoader('KhattatiRoboto')..addFont(rootBundle.load('assets/KhattatiRoboto.ttf'));
    final symbols = FontLoader('KhattatiSymbols')
      ..addFont(rootBundle.load('assets/KhattatiSymbols-Regular.ttf'));
    await common.load();
    await symbols.load();
    catalog = await Catalog.load();
  });

  test('all six schedules preserve curriculum order and exclude holidays', () {
    expect(catalog.lessons.length, 503);
    expect(catalog.byId.length, 503);
    expect(paperStyles.map((style) => style.id).toSet(), hasLength(47));
    expect(paperStyles.map((style) => style.motif).toSet(), hasLength(26));
    for (final grade in catalog.byGrade.keys) {
      final plan = AnnualPlan.example(grade, catalog);
      final assignments = plan.months.values.expand((m) => m).expand((w) => w.items).toList();
      expect(assignments.map((a) => a.lesson.id), catalog.inGrade(grade).map((l) => l.id));
      expect(assignments.map((a) => a.date).toSet(), hasLength(plan.count));
      expect(assignments.every((a) => a.date.weekday % 7 < 5), isTrue);
      expect(
        assignments.every(
          (a) => dateKey(a.date).compareTo('2027-01-24') < 0 || dateKey(a.date).compareTo('2027-02-04') > 0,
        ),
        isTrue,
      );
    }
  });

  test('full material export includes every topic from the selected grade in order', () {
    for (final grade in catalog.byGrade.keys) {
      final lessons = catalog.inGrade(grade);
      final settings = DailySettings(catalog, {
        'id': lessons.last.id,
        'count': 1,
        'date': '2026-12-21',
        'secondDate': '2027-01-06',
        'paperStyle': 'orbits',
      });
      final sheets = DailySheet.build(settings, catalog, allTopics: true);
      expect(sheets.map((sheet) => sheet.lesson.id), lessons.map((lesson) => lesson.id));
      for (final sheet in sheets) {
        expect(sheet.settings.date, isNull);
        expect(sheet.settings.secondDate, isNull);
        expect(sheet.settings.paper.id, 'orbits');
      }
      final single = DailySheet.build(settings, catalog).single;
      expect(single.settings.date, DateTime.utc(2026, 12, 21));
      expect(single.settings.secondDate, DateTime.utc(2027, 1, 6));
      expect(settings.lesson.id, lessons.last.id);
      expect(DailySheet.build(settings, catalog), hasLength(1));
    }
  });

  test('two worked examples then an independent check across every lesson and model', () {
    final numberPattern = RegExp(r'[−+]?[٠-٩0-9]+(?:٫[٠-٩0-9]+)?');
    String task(String s) {
      final inputs = numberPattern.allMatches(s).take(2).map((m) => m[0]!).toList();
      return inputs.length == 2
          ? (inputs..sort()).join('/')
          : s.split('؟').first.replaceAll(RegExp(r'[^ء-ي٠-٩0-9]'), '');
    }

    for (final lesson in catalog.lessons) {
      final settings = DailySettings(catalog, {'id': lesson.id});
      final variants = DailySheet.build(settings, catalog, samples: true);
      expect(variants, hasLength(3));
      for (final sheet in variants) {
        final key = '${lesson.id} ${sheet.style.name}';
        final examples = sheet.examples;
        expect(examples.length, greaterThanOrEqualTo(2), reason: key);
        expect(sheet.teaching.first.label, 'أتعلّم', reason: key);
        expect(sheet.teaching.skip(1).take(examples.length), orderedEquals(examples), reason: key);
        final check = sheet.teaching[examples.length + 1];
        expect(check.label, 'أتأكّد', reason: key);
        expect(check.text.trim(), isNotEmpty, reason: key);
        for (final e in examples) {
          expect(e.label, startsWith('مثال محلول'), reason: key);
          expect(e.text.trim(), isNotEmpty, reason: key);
          expect(e.text.trim().endsWith('؟'), isFalse, reason: key);
        }
        expect(
          [...examples, check].map((e) => task(e.text)).toSet(),
          hasLength(examples.length + 1),
          reason: '$key ${[...examples, check]}',
        );
      }
    }
  });

  test('the integer examples are from worked pages 14 and 15, never from the check exercises', () {
    for (final sheet in DailySheet.build(DailySettings(catalog, {'id': '6.1.3'}), catalog, samples: true)) {
      final examples = sheet.examples.map((e) => e.text).join(' ');
      expect(examples, contains('الإطفاء'));
      expect(examples, contains('غواصة'));
      final check = sheet.teaching.firstWhere((e) => e.label == 'أتأكّد');
      expect(check.text, contains('٢١'));
      expect(examples, isNot(contains('٢١')));
    }
  });

  test('new gallery contains both kinds of thumbnails and restores compatible choices', () async {
    expect(paperStyles.where((s) => s.fullWidth), hasLength(16));
    expect(paperStyles.any((s) => s.id == 'rainbow'), isFalse);
    expect(AnnualSettings({'paperStyle': 'rainbow'}).paper, paperStyles.first);
    expect(DailySettings(catalog, {'paperStyle': 'olive'}).paper.id, 'olive');
    for (final style in paperStyles) {
      for (final daily in [true, false]) {
        final bytes = await rootBundle.load(style.thumbnail(daily));
        expect(bytes.lengthInBytes, greaterThan(500));
      }
    }
    final plan = AnnualPlan.example(6, catalog);
    final first = PaperLayout.annual(plan, paperStyles.first, firstOnly: true);
    expect(first, hasLength(1));
    expect(PaperLayout.annual(plan, paperStyles.first).length, greaterThan(1));
  });

  test('invalid dates, intervals, and insufficient teaching days are rejected', () {
    for (final values in <Map<String, dynamic>>[
      {},
      {'start': '2027-02-30', 'end': '2027-03-20'},
      {'start': '2027-04-05', 'end': '2027-04-01'},
      {'start': '2026-10-01', 'end': '2027-04-30', 'days': []},
      {'start': '2027-04-01', 'end': '2027-04-05'},
      {
        'start': '2026-10-01',
        'end': '2027-04-30',
        'breaks': [
          {'start': '2028-02-01', 'end': '2028-02-02'},
        ],
      },
    ]) {
      expect(() => AnnualPlan.distribute(AnnualSettings(values), catalog), throwsFormatException);
    }
  });

  test('legacy preferences round trip and daily examples differ by model', () {
    final raw =
        jsonDecode(
              '{"id":"6.1.3","date":"2026-12-08","secondDate":"2026-12-09",'
              '"teacher":"الأستاذ علي","group":"ب","style":"mixed","count":3}',
            )
            as Map<String, dynamic>;
    final settings = DailySettings(catalog, raw);
    expect(DailySettings(catalog, settings.toJson()).toJson(), settings.toJson());
    final copies = DailySheet.build(settings, catalog, samples: true);
    expect(copies.every((s) => s.lesson.id == '6.1.3'), isTrue);
    expect(copies.map((s) => s.teaching[1].text).toSet(), hasLength(3));
    expect(copies.first.teaching.map((e) => e.label), containsAll(['أتعلّم', 'أتأكّد', 'أتحدّث']));
    expect(copies.first.practice.map((e) => e.label), contains('أفكّر'));
    final batch = DailySheet.build(settings, catalog);
    expect(batch, hasLength(3));
    expect(batch.map((s) => s.style).toSet(), hasLength(3));
    final end = DailySettings(catalog, {'id': catalog.inGrade(6).last.id, 'count': 6});
    expect(DailySheet.build(end, catalog), hasLength(1));
    for (final lesson in catalog.lessons) {
      final settings = DailySettings(catalog, {'id': lesson.id});
      final sheet = DailySheet(lesson, DailyStyle.explain, settings, catalog);
      expect(sheet.warm.text, isNotEmpty);
    }
  });

  test('per-side print margins persist and leave the physical A4 page size unchanged', () {
    const margins = (top: 5, right: 11, bottom: 12, left: 3);
    final daily = DailySettings(catalog, {'id': '6.1.3', 'margins': margins.toJson()});
    final annual = AnnualSettings({'grade': 6, 'margins': margins.toJson()});
    expect(DailySettings(catalog, daily.toJson()).margins, margins);
    expect(AnnualSettings(annual.toJson()).margins, margins);
    expect(DailySettings(catalog).margins, noPaperMargins);
    expect(AnnualSettings().margins, noPaperMargins);
    expect(readPaperMargins({'top': -2, 'right': 900}), (top: 0, right: 25, bottom: 0, left: 0));
    final model = DailySheet.build(daily, catalog).first;
    final paper = PaperLayout.daily(model).first;
    final annualPapers = PaperLayout.annual(
      AnnualPlan.example(6, catalog),
      annual.paper,
      margins: annual.margins,
    );
    const pt = 72.0 / 25.4;
    for (final page in [paper, ...annualPapers]) {
      expect(page.contentBounds.left, closeTo(3 * pt, .01));
      expect(page.contentBounds.top, closeTo(5 * pt, .01));
      expect(a4.width - page.contentBounds.right, closeTo(11 * pt, .01));
      expect(a4.height - page.contentBounds.bottom, closeTo(12 * pt, .01));
    }
  });

  test('daily and annual generate a real PDF without network or an Android print service', () async {
    final settings = DailySettings(catalog, {'id': '6.1.3', 'count': 3});
    final sheets = DailySheet.build(settings, catalog, samples: true);
    final first = PaperLayout.daily(sheets.first);
    expect(first, hasLength(1));
    expect(
      PlanPdf.fullA4.marginTop +
          PlanPdf.fullA4.marginBottom +
          PlanPdf.fullA4.marginLeft +
          PlanPdf.fullA4.marginRight,
      0,
    );
    expect(PlanPdf.fullA4.width, closeTo(a4.width, .01));
    expect(PlanPdf.fullA4.height, closeTo(a4.height, .01));
    final daily = await PlanPdf.daily(sheets);
    final plan = AnnualPlan.example(6, catalog);
    final annual = await PlanPdf.annual(plan, paperStyles.first);
    final output = Platform.environment['KHATTATI_PRINT_PROOFS'];
    if (output != null) {
      await Directory(output).create(recursive: true);
      await File('$output/Khattati-Daily-A4.pdf').writeAsBytes(daily);
      await File('$output/Khattati-Annual-A4.pdf').writeAsBytes(annual);
      for (final (key, paper) in [
        ('DAILY', first.first),
        ('ANNUAL', PaperLayout.annual(plan, paperStyles.first).first),
      ]) {
        final raster = await paper.rasterize(scale: 1.28);
        try {
          final data = await raster.toByteData(format: ui.ImageByteFormat.png);
          final bytes = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
          await File('$output/Khattati-$key.png').writeAsBytes(bytes);
          stdout.writeln('Saved Khattati-$key.png');
        } finally {
          raster.dispose();
        }
      }
    }
    for (final bytes in [daily, annual]) {
      expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
      expect(bytes.length, greaterThan(10000));
    }
  });
}

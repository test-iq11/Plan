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

  test('two worked warm-up examples, one learning example and an independent check', () {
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
        expect(sheet.warmUp, hasLength(3), reason: key);
        expect(sheet.warmUp.first.label, 'التهيئة', reason: key);
        expect(sheet.teaching.map((e) => e.label).take(3), ['أتعلّم', 'مثال', 'أتأكّد'], reason: key);
        expect(sheet.teaching.where((e) => e.label.startsWith('مثال')), hasLength(1), reason: key);
        final learn = sheet.teaching[1];
        expect(learn.text.trim(), isNotEmpty, reason: key);
        expect(learn.text.trim().endsWith('؟'), isFalse, reason: key);
        if (lesson.text('example').isNotEmpty) {
          expect(learn.text, readMap(catalog.content['learnExamples'])[lesson.id], reason: key);
          expect(task(learn.text), isNot(task(sheet.practice[4].text)), reason: key);
        }
        final check = sheet.teaching[2];
        expect(check.label, 'أتأكّد', reason: key);
        expect(check.text.trim(), isNotEmpty, reason: key);
        for (final e in examples) {
          expect(e.label, startsWith('مثال محلول'), reason: key);
          expect(e.text.trim(), isNotEmpty, reason: key);
          expect(e.text.trim().endsWith('؟'), isFalse, reason: key);
        }
        expect(
          [...examples, learn, check].map((e) => task(e.text)).toSet(),
          hasLength(4),
          reason: '$key ${[...examples, learn, check]}',
        );
      }
    }
  });

  test('discussion follows textbook page across all models and never invents a source', () async {
    final counts = List.filled(6, 0);
    var figures = 0;
    final book = readMap(catalog.content['bookTalk']);
    expect(book, hasLength(274));
    for (final lesson in catalog.lessons) {
      final settings = DailySettings(catalog, {'id': lesson.id});
      final sheets = DailySheet.build(settings, catalog, samples: true);
      final prompt = sheets.first.teaching[3];
      expect(sheets.map((s) => s.teaching[3]).toSet(), hasLength(1), reason: lesson.id);
      expect(prompt.text.trim(), isNotEmpty, reason: lesson.id);
      if (lesson.kind != 'درس' || lesson.title.startsWith('خطة حل المسألة')) {
        expect(prompt.label, 'مناقشة مقترحة', reason: lesson.id);
        expect(prompt.page, isNull);
        continue;
      }
      expect(prompt.label, 'أتحدّث', reason: lesson.id);
      expect(prompt.page, inInclusiveRange(lesson.book, lesson.book + 2), reason: lesson.id);
      expect(prompt.text, readMap(book[lesson.id])['text']);
      counts[lesson.grade - 1]++;
      if (prompt.figure case final figure?) {
        figures++;
        final pages = PaperLayout.daily(sheets.first);
        final page = pages.singleWhere((p) => p.figureAsset == figure.asset);
        final image = await page.rasterize(scale: .65);
        image.dispose();
      }
    }
    expect(counts, [56, 48, 48, 40, 39, 43]);
    expect(figures, 18);
  });

  test('the integer examples are from worked pages 14 and 15, never from the check exercises', () {
    for (final sheet in DailySheet.build(DailySettings(catalog, {'id': '6.1.3'}), catalog, samples: true)) {
      final examples = sheet.examples.map((e) => e.text).join(' ');
      expect(examples, contains('الإطفاء'));
      expect(examples, contains('غواصة'));
      final check = sheet.teaching.firstWhere((e) => e.label == 'أتأكّد');
      final talk = sheet.teaching[3];
      expect(talk.page, 16);
      expect(
        talk.text.replaceAll(RegExp(r'[\u2066\u2069]'), ''),
        'كيف أجد ناتج جمع العددين الصحيحين −١٦ و−١٩؟',
      );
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
    expect(copies.map((s) => s.examples.first.text).toSet(), hasLength(3));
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

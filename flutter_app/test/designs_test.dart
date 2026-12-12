import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khattati/brand.dart';
import 'package:khattati/daily_sheet.dart';
import 'package:khattati/main.dart';
import 'package:khattati/paper_layout.dart';
import 'package:khattati/plans.dart';

final output = Platform.environment['KHATTATI_PRINT_PROOFS'];
Future<void> capture(ui.Image image, String name) async {
  try {
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(
      '$output/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
  } finally {
    image.dispose();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Catalog catalog;
  setUpAll(() async {
    catalog = await Catalog.load();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('NotoArabic')
          ..addFont(rootBundle.load('assets/NotoSansArabic-Regular.ttf'))
          ..addFont(rootBundle.load('assets/NotoSansArabic-Bold.ttf')))
        .load();
    await (FontLoader(
      'KhattatiSymbols',
    )..addFont(rootBundle.load('assets/KhattatiSymbols-Regular.ttf'))).load();
    await (FontLoader('KhattatiRoboto')..addFont(rootBundle.load('assets/KhattatiRoboto.ttf'))).load();
    if (output != null) await Directory(output!).create(recursive: true);
  });
  test('every motif renders on daily, collection and annual sheets without changing the lesson', () async {
    final plan = AnnualPlan.example(6, catalog);
    final settings = DailySettings(catalog, {'id': '6.1.3', 'date': '2026-12-10'});
    for (final style in paperStyles) {
      settings.paper = style;
      final sheet = DailySheet.build(settings, catalog).first;
      final day = PaperLayout.daily(sheet);
      final year = PaperLayout.annual(plan, style);
      expect(day.first.style, style);
      expect(year.every((p) => p.style == style), isTrue);
      expect(sheet.lesson.id, '6.1.3');
      expect(sheet.settings.date, DateTime.utc(2026, 12, 10));
      for (final (id, page) in [('day', day.first), ('year', year.first)]) {
        final picture = await page.rasterize(scale: output == null ? .35 : 1.25);
        if (output != null) {
          await capture(picture, '$id-${style.id}');
        } else {
          picture.dispose();
        }
      }
    }
  });
  if (output != null) {
    test('render example textbook questions with and without figures', () async {
      for (final (grade, page) in [(1, 56), (2, 10), (3, 150), (4, 56), (5, 168), (6, 191)]) {
        final lesson = catalog
            .inGrade(grade)
            .singleWhere(
              (lesson) => readMap(readMap(catalog.content['bookTalk'])[lesson.id])['page'] == page,
            );
        final sheet = DailySheet.build(DailySettings(catalog, {'id': lesson.id}), catalog).first;
        for (final paper in PaperLayout.daily(sheet)) {
          await capture(await paper.rasterize(scale: 1.35), 'book-$grade-${paper.page}');
        }
      }
    });
  }
  for (final width in [320.0, 390.0, 980.0]) {
    testWidgets('choose each plan design independently at $width pixels', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 852);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(PlanStore.channel, (_) => null);
      addTearDown(() => messenger.setMockMethodCallHandler(PlanStore.channel, null));
      final store = PlanStore(
        DailySettings(catalog, {'id': '6.1.3', 'date': '2026-12-13', 'secondDate': '2026-12-14'}),
        AnnualSettings({'grade': 6, 'start': '2026-10-01', 'end': '2027-04-30', 'paperStyle': 'olive'}),
        true,
      );
      final boundary = GlobalKey();
      final theme = plannerTheme(false);
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme,
            locale: const Locale('ar', 'IQ'),
            supportedLocales: const [Locale('ar', 'IQ')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: PlanHome(catalog: catalog, store: store),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> snap(String name) async {
        if (output == null) return;
        await tester.runAsync(() async {
          final obj = boundary.currentContext!.findRenderObject() as RenderRepaintBoundary;
          await capture(await obj.toImage(), 'ui-${width.toInt()}-$name');
        });
      }

      await snap('daily');
      Future<void> tap(String title) async {
        final found = find.text(title).first;
        await tester.ensureVisible(found);
        await tester.tap(found);
        await tester.pumpAndSettle();
      }

      await tap('تصميم الورقة');
      await snap('gallery');
      expect(find.descendant(of: find.byType(GridView), matching: find.byType(Image)), findsWidgets);
      await tap('بعرض الورقة');
      await tap('ديوان الذهب');
      await tester.tap(find.byTooltip('التصميم التالي'));
      await tester.pumpAndSettle();
      expect(find.text('الكتاب الزمردي'), findsOneWidget);
      await snap('wide');
      await tap('اعتماد هذا التصميم');
      expect(store.daily.paper.id, 'jade');
      expect(store.annual.paper.id, 'olive');
      await tap('تصميم الورقة');
      await tap('زخارف');
      await tap('بستان الياسمين');
      await snap('detail');
      await tap('اعتماد هذا التصميم');
      expect(store.daily.paper.id, 'jasmine');
      expect(store.annual.paper.id, 'olive');
      await tap('الخطة السنوية');
      await snap('annual');
      await tap('تصميم الورقة');
      await tap('زخارف');
      await tap('مدارات النجوم');
      await tap('اعتماد هذا التصميم');
      expect(store.annual.paper.id, 'orbits');
      expect(store.daily.paper.id, 'jasmine');
      expect(tester.takeException(), isNull);
    });
  }
}

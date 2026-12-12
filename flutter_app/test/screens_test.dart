import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khattati/main.dart';
import 'package:khattati/plan_controls.dart';
import 'package:khattati/plans.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Catalog catalog;
  setUpAll(() async => catalog = await Catalog.load());

  testWidgets('cold start loads both planning destinations and switches them offline', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(PlanStore.channel, (_) => null);
    addTearDown(() => messenger.setMockMethodCallHandler(PlanStore.channel, null));

    await tester.pumpWidget(const KhattatiApp());
    // Catalog decoding uses Flutter's background isolate for large assets.
    // Give real I/O time to complete before settling the animated loading screen.
    for (var i = 0; i < 100 && find.byType(PlanHome).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(PlanHome), findsOneWidget);
    await tester.pumpAndSettle();
    final daily = find.bySemanticsIdentifier('plan_daily');
    final annual = find.bySemanticsIdentifier('plan_annual');
    expect(daily, findsOneWidget);
    expect(annual, findsOneWidget);
    expect(find.text('تفاصيل الدرس'), findsOneWidget);
    await tester.tap(annual);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('annual-sample')), findsOneWidget);
    await tester.tap(daily);
    await tester.pumpAndSettle();
    expect(find.text('تفاصيل الدرس'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the Flutter routes show daily sections and open a topic from annual planning', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      PlanStore.channel,
      (MethodCall call) async => null,
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        PlanStore.channel,
        null,
      ),
    );
    final store = PlanStore(DailySettings(catalog, {'id': '6.1.3'}), AnnualSettings({'grade': 6}), false);
    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: PlanHome(catalog: catalog, store: store),
        ),
      ),
    );
    final dates = find.byType(PlanDateCard);
    expect(dates, findsNWidgets(2));
    expect(tester.getSize(dates.first), tester.getSize(dates.last));
    await tester.tap(find.text('جمع الأعداد الصحيحة'));
    await tester.pumpAndSettle();
    expect(find.text('اختر موضوع الدرس'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'جمع الأعداد');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'جمع الأعداد الصحيحة'));
    await tester.pumpAndSettle();
    final export = find.text('تحميل خطة المادة كاملة');
    await tester.ensureVisible(export);
    await tester.tap(export);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('${number(catalog.inGrade(6).length)} موضوعًا'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('تبقى خانات اليوم والتاريخ فارغة'), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('paper-preview-or-share')));
    await tester.tap(find.byKey(const Key('paper-preview-or-share')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الهوامش'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('ضيقة ٥ مم'));
    await tester.pump();
    await tester.tap(find.byTooltip('زيادة هامش أعلى'));
    await tester.pump();
    await tester.tap(find.text('تطبيق'));
    await tester.pumpAndSettle();
    expect(store.daily.margins, (top: 6, right: 5, bottom: 5, left: 5));
    expect(store.annual.margins, noPaperMargins);
    await tester.tap(find.text('المحتوى'));
    await tester.pumpAndSettle();
    final preview = find.byType(ListView);
    final firstSession = find.text('الحصة الأولى');
    await tester.scrollUntilVisible(
      firstSession,
      250,
      scrollable: find.descendant(of: preview, matching: find.byType(Scrollable)),
    );
    expect(firstSession, findsOneWidget);
    final labels = [
      'التهيئة',
      'مثال محلول ١  ص ١٤',
      'مثال محلول ٢  ص ١٥',
      'التدريس (الشرح والتفسير)',
      'أتعلّم',
      'مثال',
      'أتأكّد',
      'أتحدّث  ص ١٦',
    ];
    final positions = labels.map((label) => tester.getTopLeft(find.text(label)).dy).toList();
    expect(positions, orderedEquals([...positions]..sort()));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('الخطة السنوية'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('annual-sample')));
    await tester.tap(find.byKey(const Key('annual-sample')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الهوامش'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('قياسية ١٠ مم'));
    await tester.pump();
    await tester.tap(find.text('تطبيق'));
    await tester.pumpAndSettle();
    expect(store.annual.margins, uniformPaperMargins(10));
    expect(store.daily.margins.top, 6);
    await tester.tap(find.text('الجدول'));
    await tester.pumpAndSettle();
    final sample = AnnualPlan.example(6, catalog);
    final assignment = sample.months.values.expand((m) => m).expand((w) => w.items).first;
    final topic = find.byKey(ValueKey(assignment.lesson.id));
    await tester.scrollUntilVisible(
      topic,
      260,
      scrollable: find.descendant(of: preview, matching: find.byType(Scrollable)),
    );
    await tester.tap(topic);
    await tester.pumpAndSettle();
    expect(store.daily.lesson.id, assignment.lesson.id);
    expect(store.daily.date, assignment.date);
    expect(find.text('معاينة الخطة اليومية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khattati/main.dart';
import 'package:khattati/plans.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Catalog catalog;
  setUpAll(() async => catalog = await Catalog.load());

  testWidgets('the Flutter routes show daily sections and open a topic from annual planning', (tester) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      PlanStore.channel, (MethodCall call) async => null,
    );
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(PlanStore.channel, null));
    final store = PlanStore(DailySettings(catalog, {'id': '6.1.3'}), AnnualSettings({'grade': 6}), false);
    await tester.pumpWidget(MaterialApp(
      home: Directionality(textDirection: TextDirection.rtl, child: PlanHome(catalog: catalog, store: store)),
    ));
    await tester.ensureVisible(find.byKey(const Key('daily-preview')));
    await tester.tap(find.byKey(const Key('daily-preview')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('هوامش الطباعة'));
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
    await tester.scrollUntilVisible(firstSession, 250, scrollable: find.descendant(of: preview, matching: find.byType(Scrollable)));
    expect(firstSession, findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('الخطة السنوية'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('annual-sample')));
    await tester.tap(find.byKey(const Key('annual-sample')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('هوامش الطباعة'));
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
    await tester.scrollUntilVisible(topic, 260, scrollable: find.descendant(of: preview, matching: find.byType(Scrollable)));
    await tester.tap(topic);
    await tester.pumpAndSettle();
    expect(store.daily.lesson.id, assignment.lesson.id);
    expect(store.daily.date, assignment.date);
    expect(find.text('معاينة الخطة اليومية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

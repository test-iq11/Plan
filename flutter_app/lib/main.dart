import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'daily_sheet.dart';
import 'paper_gallery.dart';
import 'paper_layout.dart';
import 'paper_tools.dart';
import 'plan_controls.dart';
import 'plan_pdf.dart';
import 'plans.dart';
import 'preview.dart';

const ink = Color(0xff152643);
const blue = Color(0xff294ec6);
const background = Color(0xfff5f7fc);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KhattatiApp());
}

class KhattatiApp extends StatelessWidget {
  const KhattatiApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'خطتي',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar', 'IQ'),
    supportedLocales: const [Locale('ar', 'IQ')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'NotoArabic',
      fontFamilyFallback: paperFontFallback,
      colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue, surface: Colors.white),
      scaffoldBackgroundColor: background,
      inputDecorationTheme: const InputDecorationTheme(
        filled: true, fillColor: Color(0xfffbfcff),
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
      ),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: ink),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        minimumSize: const Size(44, 44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      )),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        side: const BorderSide(color: Color(0xffdee5f0)),
      )),
    ),
    home: const _Startup(),
  );
}

class _Startup extends StatefulWidget {
  const _Startup();
  @override
  State<_Startup> createState() => _StartupState();
}

class _StartupState extends State<_Startup> {
  static Future<(Catalog, PlanStore)> load() async {
    final catalog = await Catalog.load();
    return (catalog, await PlanStore.load(catalog));
  }
  Future<(Catalog, PlanStore)> _initial = load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _initial,
    builder: (context, snapshot) {
      final data = snapshot.data;
      if (data != null) return PlanHome(catalog: data.$1, store: data.$2);
      return Scaffold(body: Center(child: snapshot.hasError
          ? FilledButton.icon(onPressed: () => setState(() => _initial = load()),
              icon: const Icon(Icons.refresh), label: const Text('تعذّر فتح الخطط. أعد المحاولة'))
          : const CircularProgressIndicator(semanticsLabel: 'فتح الخطط')));
    },
  );
}

class PlanHome extends StatefulWidget {
  const PlanHome({super.key, required this.catalog, required this.store});
  final Catalog catalog;
  final PlanStore store;
  @override
  State<PlanHome> createState() => _PlanHomeState();
}

class _PlanHomeState extends State<PlanHome> {
  int tab = 0;
  AnnualPlan? annualReport;
  bool saveNotice = false;
  final scroll = ScrollController();
  Catalog get catalog => widget.catalog;
  PlanStore get store => widget.store;
  DailySettings get daily => store.daily;
  AnnualSettings get annual => store.annual;

  @override
  void initState() {
    super.initState();
    if (store.generated) {
      try {
        annualReport = AnnualPlan.distribute(annual, catalog);
      } on FormatException {
        store.generated = false;
      }
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void persist() async {
    try {
      await store.save();
      saveNotice = false;
    } catch (_) {
      if (!mounted || saveNotice) return;
      saveNotice = true;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر حفظ الإعدادات على الجهاز.')));
    }
  }

  void edit(VoidCallback action, {bool resetAnnual = false}) {
    setState(() {
      action();
      if (resetAnnual) {
        annualReport = null;
        store.generated = false;
      }
    });
    persist();
  }

  void switchTab(int value) {
    FocusScope.of(context).unfocus();
    setState(() => tab = value);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void dailyPreview({bool samples = false}) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) =>
      DailyPreview(
        sheets: DailySheet.build(daily, catalog, samples: samples),
        samples: samples,
        catalog: catalog,
        onMargins: (value) => edit(() => daily.margins = value),
      ),
    ));
  }

  Future<void> annualPreview(AnnualPlan report) async {
    FocusScope.of(context).unfocus();
    final selection = await Navigator.of(context).push<Assignment>(MaterialPageRoute(builder: (_) => AnnualPreview(
      plan: report,
      initialStyle: annual.paper,
      initialMargins: annual.margins,
      onMargins: (value) => edit(() => annual.margins = value),
      onStyle: (value) => edit(() => annual.paper = value),
    )));
    if (!mounted || selection == null) return;
    edit(() {
      daily.lesson = selection.lesson;
      daily.date = selection.date;
    });
    switchTab(0);
    dailyPreview();
  }

  AnnualPlan currentAnnualPlan() {
    final report = annualReport;
    if (report != null) return report;
    final next = AnnualPlan.distribute(annual, catalog);
    edit(() {
      annualReport = next;
      store.generated = true;
    });
    return next;
  }

  void openAnnual({bool sample = false}) {
    try {
      annualPreview(sample ? AnnualPlan.example(annual.grade, catalog) : currentAnnualPlan());
    } on FormatException catch (error) {
      FocusScope.of(context).unfocus();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message.toString())));
    }
  }

  Widget paperTools() {
    final yearly = tab == 1;
    final grade = yearly ? annual.grade : daily.lesson.grade;
    Future<Uint8List> annualFile() =>
        PlanPdf.annual(currentAnnualPlan(), annual.paper, margins: annual.margins);
    return PaperTools(
      grade: grade, topicCount: catalog.inGrade(grade).length, annual: yearly,
      margins: yearly ? annual.margins : daily.margins,
      onMargins: (value) => edit(() {
        if (yearly) {
          annual.margins = value;
        } else {
          daily.margins = value;
        }
      }),
      onPreview: yearly ? () => openAnnual() : () => dailyPreview(),
      buildPdf: yearly ? annualFile : () => PlanPdf.daily(DailySheet.build(daily, catalog)),
      buildCollection: yearly ? (_) => annualFile() :
        (progress) => PlanPdf.dailyCollection(DailySettings(catalog, daily.toJson()), catalog, onProgress: progress),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 54,
      shape: const Border(bottom: BorderSide(color: Color(0xffdee5f0))),
      title: const Row(children: [
        DecoratedBox(
          decoration: BoxDecoration(color: Color(0xff294ec6), borderRadius: BorderRadius.all(Radius.circular(13))),
          child: Padding(padding: EdgeInsets.all(7), child: CustomPaint(size: Size(21, 21), painter: _BrandBook())),
        ),
        SizedBox(width: 10),
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('خطتي', style: TextStyle(fontSize: 17, height: 1.1, fontWeight: FontWeight.w700)),
          Text('خطط تدريس الرياضيات', style: TextStyle(fontSize: 10, color: controlMuted)),
        ]),
      ]),
    ),

    body: SingleChildScrollView(
      controller: scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(11, 11, 11, 24),
      child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _HeroBanner(annual: tab == 1),
          const SizedBox(height: 11),
          LayoutBuilder(builder: (context, bounds) {
            final form = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (tab == 0) dailyForm() else annualForm(),
              const SizedBox(height: 10),
              paperTools(),
            ]);
            final paper = documentTeaser();
            if (bounds.maxWidth >= 760) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 360, child: form),
                const SizedBox(width: 14),
                Expanded(child: paper),
              ]);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              form, const SizedBox(height: 11), paper,
            ]);
          }),
        ]),
      )),
    ),

    bottomNavigationBar: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 3, 11, 7),
        child: Center(heightFactor: 1, child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: controlLine),
              boxShadow: const [BoxShadow(color: Color(0x30263b63), blurRadius: 18, offset: Offset(0, 4))],
            ),
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Row(children: [
                _PlanTab(label: 'الخطة اليومية', icon: Icons.menu_book_outlined,
                    selected: tab == 0, tap: () => switchTab(0)),
                const SizedBox(width: 5),
                _PlanTab(label: 'الخطة السنوية', icon: Icons.calendar_month_outlined,
                    selected: tab == 1, tap: () => switchTab(1)),
              ]),
            ),
          ),
        )),
      ),
    ),
  );

  Widget documentTeaser() {
    final report = annualReport;
    final paper = tab == 0
        ? PaperLayout.daily(DailySheet.build(daily, catalog).first).first
        : report == null ? null : PaperLayout.annual(report, annual.paper, margins: annual.margins).first;
    if (paper == null) {
      return const FormCard(title: 'جدول الخطة السنوية', icon: Icons.calendar_month_outlined, children: [
        Text('حدّد تاريخَي الدوام وأيام التدريس ثم اضغط «معاينة الورقة».'),
      ]);
    }
    return FormCard(title: 'معاينة الورقة', icon: Icons.description_outlined, children: [
      InkWell(
        onTap: tab == 0 ? dailyPreview : () => annualPreview(report!),
        child: PaperThumbnail(paper: paper),
      ),
    ]);
  }

  Widget dailyForm() {
    final lesson = daily.lesson;
    return FormCard(title: 'إعداد ورقة الدرس', icon: Icons.description_outlined, children: [
      PlanPair(
        first: PlanPicker<int>(
          label: 'الصف', value: lesson.grade, icon: Icons.school_outlined,
          displayValue: 'الصف ${grades[lesson.grade - 1]}',
          values: {for (var g = 1; g <= 6; g++) g: gradeName(g)},
          onChanged: (grade) => edit(() => daily.lesson =
            catalog.defaultLesson(grade, catalog.chapters(grade).keys.first)),
        ),
        second: PlanPicker<int>(
          label: 'الفصل', value: lesson.chapter, values: catalog.chapters(lesson.grade),
          icon: Icons.layers_outlined,
          onChanged: (chapter) => edit(() => daily.lesson = catalog.defaultLesson(lesson.grade, chapter)),
        ),
      ),
      PlanPicker<String>(
        label: 'موضوع الدرس', value: lesson.id, searchable: true,
        icon: Icons.menu_book_outlined,
        values: {for (final item in catalog.inChapter(lesson.grade, lesson.chapter)) item.id: item.title},
        onChanged: (value) => edit(() => daily.lesson = catalog.byId[value]!),
      ),
      const Divider(height: 1, color: controlLine),
      PlanPair(
        first: PlanDateCard(label: 'تاريخ الحصة الأولى', value: daily.date, onChanged: (value) {
          if (value != null) edit(() => daily.date = value);
        }),
        second: PlanDateCard(label: 'تاريخ الحصة الثانية', value: daily.secondDate, clearable: true,
            onChanged: (value) => edit(() => daily.secondDate = value)),
      ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero, childrenPadding: const EdgeInsets.only(bottom: 6),
        leading: const Icon(Icons.tune, color: controlBlue, size: 19),
        title: const Text('خيارات الورقة', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        children: [
          PlanPair(
            first: textField('اسم المعلم', daily.teacher, 80, (value) { daily.teacher = value; persist(); }),
            second: textField('الشعبة', daily.group, 40, (value) { daily.group = value; persist(); }),
          ),
          const SizedBox(height: 10),
          PlanPair(
            first: PlanPicker<String>(
              label: 'نموذج الورقة', value: daily.style?.name ?? 'mixed', icon: Icons.layers_outlined,
              values: {'mixed': 'نماذج متنوعة', for (final model in DailyStyle.values) model.name: model.label},
              onChanged: (value) => edit(() => daily.style =
                DailyStyle.values.where((model) => model.name == value).firstOrNull),
            ),
            second: PlanPicker<int>(
              label: 'عدد الأوراق', value: daily.count, icon: Icons.description_outlined,
              values: {for (final n in [1, 3, 6]) n: number(n)},
              onChanged: (value) => edit(() => daily.count = value),
            ),
          ),
          const SizedBox(height: 7),
          Align(alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => dailyPreview(samples: true),
              icon: const Icon(Icons.layers_outlined, size: 17),
              label: const Text('عرض النماذج الثلاثة'),
            ),
          ),
        ],
      ),
    ]);
  }

  Widget annualForm() => FormCard(
    title: 'إعداد العام الدراسي', icon: Icons.date_range_outlined,
    children: [
      PlanPicker<int>(
        label: 'الصف', value: annual.grade, icon: Icons.school_outlined,
        values: {for (var g = 1; g <= 6; g++) g: gradeName(g)},
        onChanged: (value) => edit(() => annual.grade = value, resetAnnual: true),
      ),
      PlanPair(
        first: PlanDateCard(label: 'بداية الدوام', value: annual.start, clearable: true,
            onChanged: (value) => edit(() => annual.start = value, resetAnnual: true)),
        second: PlanDateCard(label: 'نهاية الدوام', value: annual.end, clearable: true,
            onChanged: (value) => edit(() => annual.end = value, resetAnnual: true)),
      ),
      stylePicker(context, annual.paper, (value) => edit(() => annual.paper = value)),
      ExpansionTile(
        tilePadding: EdgeInsets.zero, childrenPadding: const EdgeInsets.only(bottom: 7),
        leading: const Icon(Icons.tune, color: controlBlue, size: 19),
        title: const Text('أيام التدريس والعطل', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        children: [
          Wrap(spacing: 6, runSpacing: 3, children: [
            for (final (i, label) in weekdays.indexed)
              FilterChip(label: Text(label), selected: annual.days.contains(i), onSelected: (selected) =>
                edit(() {
                  if (selected) {
                    annual.days.add(i);
                  } else {
                    annual.days.remove(i);
                  }
                }, resetAnnual: true)),
          ]),
          for (final period in annual.breaks) Padding(
            key: ObjectKey(period),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: DecoratedBox(
              decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(12)),
              child: Padding(padding: const EdgeInsets.all(10), child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  textField('اسم الفترة', period.name, 60,
                      (value) => edit(() => period.name = value, resetAnnual: true)),
                  const SizedBox(height: 8),
                  PlanPair(
                    first: PlanDateCard(label: 'من', value: period.start, clearable: true,
                        onChanged: (value) => edit(() => period.start = value, resetAnnual: true)),
                    second: PlanDateCard(label: 'إلى', value: period.end, clearable: true,
                        onChanged: (value) => edit(() => period.end = value, resetAnnual: true)),
                  ),
                  Align(alignment: AlignmentDirectional.centerEnd, child: TextButton.icon(
                    onPressed: () => edit(() => annual.breaks.remove(period), resetAnnual: true),
                    icon: const Icon(Icons.delete_outline, size: 18), label: const Text('حذف الفترة'),
                  )),
                ],
              )),
            ),
          ),
          const SizedBox(height: 7),
          Align(alignment: AlignmentDirectional.centerStart, child: OutlinedButton.icon(
            onPressed: annual.breaks.length < 40
                ? () => edit(() => annual.breaks.add(SchoolBreak()), resetAnnual: true) : null,
            icon: const Icon(Icons.add, size: 18),
            label: Text(annual.breaks.length < 40 ? 'إضافة فترة' : 'الحد الأقصى ٤٠ فترة'),
          )),
        ],
      ),
      Align(alignment: AlignmentDirectional.centerStart, child: TextButton.icon(
        key: const Key('annual-sample'), onPressed: () => openAnnual(sample: true),
        icon: const Icon(Icons.layers_outlined, size: 18), label: const Text('عرض مثال'),
      )),
    ],
  );
}

Widget textField(String label, String initial, int max, ValueChanged<String> onChanged) =>
  TextFormField(initialValue: initial, maxLength: max, onChanged: onChanged,
    decoration: InputDecoration(labelText: label, counterText: ''));

class FormCard extends StatelessWidget {
  const FormCard({super.key, required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero, elevation: 0, color: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13),
        side: const BorderSide(color: Color(0xffdee5f0))),
    child: Padding(padding: const EdgeInsets.all(12), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Icon(icon, color: blue), const SizedBox(width: 9),
          Expanded(child: Text(title, style: const TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 16)))]),
        for (final child in children) ...[const SizedBox(height: 9), child],
      ],
    )),
  );
}

class _PlanTab extends StatelessWidget {
  const _PlanTab({required this.label, required this.icon, required this.selected, required this.tap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(selected: selected, child: Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: selected ? const LinearGradient(colors: [Color(0xff3159d5), Color(0xff2448b6)]) : null,
          borderRadius: BorderRadius.circular(15),
          boxShadow: selected ? const [BoxShadow(color: Color(0x30254ccb), blurRadius: 6, offset: Offset(0, 2))] : null,
        ),
        child: InkWell(
          onTap: tap, borderRadius: BorderRadius.circular(15),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 18, color: selected ? Colors.white : controlMuted),
              const SizedBox(width: 6),
              Flexible(child: Text(label, style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w700, color: selected ? Colors.white : controlMuted,
              ))),
            ]),
          ),
        ),
      ),
    )),
  );
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.annual});
  final bool annual;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, limits) {
    final wide = limits.maxWidth > 720;
    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: ColoredBox(
        color: const Color(0xff10244d),
        child: Stack(children: [
          Positioned.fill(child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: wide ? .53 : .75,
              heightFactor: 1,
              child: Image.asset('assets/preview-hero.webp', fit: BoxFit.cover),
            ),
          )),
          const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerRight, end: Alignment.centerLeft,
              colors: [Color(0xff10244d), Color(0xff10244d), Color(0xcd10244d), Color(0x0010244d)],
              stops: [0, .45, .59, .85],
            ),
          ))),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: wide ? 122 : 91),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(widthFactor: wide ? .73 : .84, child: Padding(
                padding: EdgeInsets.symmetric(horizontal: wide ? 24 : 12, vertical: 12),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(annual ? 'الخطة السنوية' : 'الخطة اليومية',
                      style: TextStyle(color: Colors.white, fontSize: wide ? 33 : 25, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 5),
                    Text(
                      annual ? 'وزّع موضوعات الرياضيات بين تاريخَي بداية الدوام ونهايته.'
                          : 'خطّط للحصتين وراجع ورقة الدرس قبل طباعتها.',
                      style: const TextStyle(color: Color(0xffe1ebff), fontSize: 13),
                    ),
                  ],
                ),
              )),
            ),
          ),
        ]),
      ),
    );
  });
}

class _BrandBook extends CustomPainter {
  const _BrandBook();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final path = Path()
      ..moveTo(4, 19)
      ..lineTo(4, 5)
      ..quadraticBezierTo(4, 3, 6, 3)
      ..lineTo(20, 3)
      ..lineTo(20, 21)
      ..lineTo(6, 21)
      ..cubicTo(3.34, 21, 3.34, 17, 6, 17)
      ..lineTo(20, 17)
      ..moveTo(8, 7)
      ..lineTo(16, 7)
      ..moveTo(8, 11)
      ..lineTo(14, 11);
    canvas.drawPath(path, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BrandBook oldDelegate) => false;
}

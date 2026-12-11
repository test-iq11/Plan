import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'daily_sheet.dart';
import 'paper_gallery.dart';
import 'paper_layout.dart';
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
  String? annualError;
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
        annualError = null;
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

  void generate({bool sample = false}) {
    try {
      final report = sample ? AnnualPlan.example(annual.grade, catalog) : AnnualPlan.distribute(annual, catalog);
      setState(() {
        annualError = null;
        if (!sample) {
          annualReport = report;
          store.generated = true;
        }
      });
      if (!sample) persist();
      annualPreview(report);
    } on FormatException catch (err) {
      FocusScope.of(context).unfocus();
      setState(() => annualError = err.message.toString());
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(annualError!)));
    }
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
        Text('خطتي', style: TextStyle(fontWeight: FontWeight.w700)),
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
            final form = tab == 0 ? dailyForm() : annualForm();
            final paper = documentTeaser();
            if (bounds.maxWidth >= 760) {
              return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 300, child: form),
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
    bottomNavigationBar: DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white, border: Border(top: BorderSide(color: Color(0xffdee5f0))),
      ),
      child: SafeArea(top: false, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        child: Row(children: [
          _PlanTab(label: 'الخطة اليومية', icon: Icons.menu_book_outlined,
              selected: tab == 0, tap: () => switchTab(0)),
          const SizedBox(width: 4),
          _PlanTab(label: 'الخطة السنوية', icon: Icons.calendar_month_outlined,
              selected: tab == 1, tap: () => switchTab(1)),
        ]),
      )),
    ),
  );

  Widget documentTeaser() {
    final report = annualReport;
    final paper = tab == 0
        ? PaperLayout.daily(DailySheet.build(daily, catalog).first).first
        : report == null ? null : PaperLayout.annual(report, annual.paper, margins: annual.margins).first;
    if (paper == null) {
      return const FormCard(title: 'جدول الخطة السنوية', icon: Icons.calendar_month_outlined, children: [
        Text('حدّد تاريخَي الدوام وأيام تدريس الرياضيات ثم اضغط «توزيع الخطة».'),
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
    return FormCard(title: 'إعداد الورقة', icon: Icons.description_outlined, children: [
        gradePicker(lesson.grade, (grade) => edit(() => daily.lesson =
            catalog.defaultLesson(grade, catalog.chapters(grade).keys.first))),
        select<int>('الفصل', lesson.chapter, catalog.chapters(lesson.grade),
            (chapter) => edit(() => daily.lesson = catalog.defaultLesson(lesson.grade, chapter))),
        select<String>('موضوع الدرس', lesson.id, {
          for (final item in catalog.inChapter(lesson.grade, lesson.chapter))
            item.id: item.kind == 'درس' ? item.title : '${item.title} · ${item.kind}',
        }, (value) => edit(() => daily.lesson = catalog.byId[value]!)),

        WrapFields(children: [
          DateField(label: 'تاريخ الحصة الأولى', value: daily.date, onChanged: (value) {
            if (value != null) edit(() => daily.date = value);
          }),
          DateField(label: 'تاريخ الحصة الثانية', value: daily.secondDate, clearable: true,
              onChanged: (value) => edit(() => daily.secondDate = value)),
        ]),
        WrapFields(children: [
          textField('اسم المعلم', daily.teacher, 80, (value) { daily.teacher = value; persist(); }),
          textField('الشعبة', daily.group, 40, (value) { daily.group = value; persist(); }),
        ]),

        select<String>('نموذج الورقة', daily.style?.name ?? 'mixed',
            {'mixed': 'نماذج متنوعة', for (final s in DailyStyle.values) s.name: s.label},
            (value) => edit(() => daily.style = DailyStyle.values.where((s) => s.name == value).firstOrNull)),
        select<int>('عدد أوراق الدروس', daily.count, {for (final n in [1, 3, 6]) n: number(n)},
            (value) => edit(() => daily.count = value)),
        Wrap(spacing: 10, runSpacing: 8, children: [
          FilledButton.icon(key: const Key('daily-preview'), onPressed: dailyPreview,
              icon: const Icon(Icons.description_outlined), label: const Text('معاينة الأوراق')),
          OutlinedButton.icon(onPressed: () => dailyPreview(samples: true),
              icon: const Icon(Icons.layers_outlined), label: const Text('عرض النماذج الثلاثة')),
        ]),
    ]);
  }

  Widget annualForm() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    FormCard(title: 'إعداد العام الدراسي', icon: Icons.date_range_outlined, children: [
      gradePicker(annual.grade, (value) => edit(() => annual.grade = value, resetAnnual: true)),
      WrapFields(children: [
        DateField(label: 'بداية الدوام', value: annual.start, clearable: true,
            onChanged: (value) => edit(() => annual.start = value, resetAnnual: true)),
        DateField(label: 'نهاية الدوام', value: annual.end, clearable: true,
            onChanged: (value) => edit(() => annual.end = value, resetAnnual: true)),
      ]),
      const Text('أيام تدريس الرياضيات', style: TextStyle(fontWeight: FontWeight.w700)),
      Wrap(spacing: 6, runSpacing: 3, children: [
        for (final (i, label) in weekdays.indexed)
          FilterChip(label: Text(label), selected: annual.days.contains(i), onSelected: (selected) =>
            edit(() { if (selected) { annual.days.add(i); } else { annual.days.remove(i); } }, resetAnnual: true)),
      ]),
    ]),
    const SizedBox(height: 12),
    FormCard(title: 'العطل وفترات الامتحانات', icon: Icons.event_busy_outlined, children: [
      for (final period in annual.breaks) Container(
        key: ObjectKey(period),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          textField('اسم الفترة', period.name, 60, (value) => edit(() => period.name = value, resetAnnual: true)),
          const SizedBox(height: 10),
          WrapFields(children: [
            DateField(label: 'من', value: period.start, clearable: true,
                onChanged: (value) => edit(() => period.start = value, resetAnnual: true)),
            DateField(label: 'إلى', value: period.end, clearable: true,
                onChanged: (value) => edit(() => period.end = value, resetAnnual: true)),
          ]),
          Align(alignment: AlignmentDirectional.centerEnd, child: TextButton.icon(
            onPressed: () => edit(() => annual.breaks.remove(period), resetAnnual: true),
            icon: const Icon(Icons.delete_outline), label: const Text('حذف الفترة'),
          )),
        ]),
      ),
      OutlinedButton.icon(onPressed: annual.breaks.length < 40
          ? () => edit(() => annual.breaks.add(SchoolBreak()), resetAnnual: true) : null,
        icon: const Icon(Icons.add), label: Text(annual.breaks.length < 40 ? 'إضافة فترة' : 'الحد الأقصى ٤٠ فترة')),
    ]),
    const SizedBox(height: 12),
    FormCard(title: 'الورقة والتوزيع', icon: Icons.assignment_outlined, children: [
      stylePicker(context, annual.paper, (value) => edit(() => annual.paper = value)),
      if (annualError != null) Text(annualError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      Wrap(spacing: 10, runSpacing: 8, children: [
        FilledButton.icon(onPressed: generate, key: const Key('annual-generate'),
            icon: const Icon(Icons.calendar_month_outlined), label: const Text('توزيع الخطة')),
        OutlinedButton.icon(onPressed: () => generate(sample: true), key: const Key('annual-sample'),
            icon: const Icon(Icons.layers_outlined), label: const Text('عرض مثال')),
        if (annualReport case final report?) OutlinedButton.icon(onPressed: () => annualPreview(report),
            icon: const Icon(Icons.description_outlined), label: const Text('معاينة الخطة المحفوظة')),
      ]),
    ]),
  ]);
}

Widget gradePicker(int grade, ValueChanged<int> changed) =>
    select('الصف', grade, {for (var g = 1; g <= 6; g++) g: gradeName(g)}, changed);

Widget select<T>(String label, T value, Map<T, String> values, ValueChanged<T> changed) =>
  InputDecorator(
    decoration: InputDecoration(labelText: label, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3)),
    child: DropdownButtonHideUnderline(child: DropdownButton<T>(
      value: value, isExpanded: true, itemHeight: null, menuMaxHeight: 430,
      onChanged: (value) { if (value != null) changed(value); },
      selectedItemBuilder: (context) => [for (final text in values.values)
        Align(alignment: AlignmentDirectional.centerStart, child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis))],
      items: [for (final item in values.entries) DropdownMenuItem(
        value: item.key, child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(item.value)),
      )],
    )),
  );

Widget textField(String label, String initial, int max, ValueChanged<String> onChanged) =>
  TextFormField(initialValue: initial, maxLength: max, onChanged: onChanged,
    decoration: InputDecoration(labelText: label, counterText: ''));

class DateField extends StatelessWidget {
  const DateField({super.key, required this.label, required this.value, required this.onChanged, this.clearable = false});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool clearable;

  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: OutlinedButton(
      style: OutlinedButton.styleFrom(alignment: AlignmentDirectional.centerStart,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
      onPressed: () async {
        final date = value;
        final initial = date != null && date.year >= 1900 && date.year <= 2199
            ? DateTime(date.year, date.month, date.day) : DateTime.now();
        final selected = await showDatePicker(context: context,
          initialDate: initial,
          firstDate: DateTime(1900), lastDate: DateTime(2199, 12, 31));
        if (selected != null && context.mounted) {
          onChanged(DateTime.utc(selected.year, selected.month, selected.day));
        }
      },
      child: Row(children: [
        const Icon(Icons.calendar_today_outlined, size: 19),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(value == null ? 'اختيار التاريخ' : fullDate(value!)),
        ])),
      ]),
    )),
    if (clearable && value != null)
      IconButton(onPressed: () => onChanged(null), tooltip: 'مسح $label', icon: const Icon(Icons.close)),
  ]);
}

class WrapFields extends StatelessWidget {
  const WrapFields({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, bounds) {
    final width = bounds.maxWidth;
    final columns = width >= 306 ? 2 : 1;
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final field in children) SizedBox(width: (width - (columns - 1) * 10) / columns, child: field),
    ]);
  });
}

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
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Icon(icon, color: blue), const SizedBox(width: 9),
          Expanded(child: Text(title, style: const TextStyle(color: ink, fontWeight: FontWeight.w700, fontSize: 16)))]),
        for (final child in children) ...[const SizedBox(height: 12), child],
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
      color: selected ? const Color(0xffeaf0ff) : Colors.white,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: tap, borderRadius: BorderRadius.circular(9),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 19, color: selected ? blue : ink),
            const SizedBox(width: 6),
            Flexible(child: Text(label, style: TextStyle(
              fontSize: 13, fontWeight: FontWeight.w700, color: selected ? blue : ink,
            ))),
          ]),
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
            constraints: BoxConstraints(minHeight: wide ? 145 : 112),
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
                      annual ? 'وزّع منهج الرياضيات على أسابيع الدوام بحسب ترتيب موضوعاته.'
                          : 'اختر الصف والدرس وشكل الورقة، ثم عاين خطتك واطبعها.',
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

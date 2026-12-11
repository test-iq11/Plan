import 'dart:convert';

import 'package:flutter/services.dart';

const grades = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس'];
const weekdays = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
const months = ['كانون الثاني', 'شباط', 'آذار', 'نيسان', 'أيار', 'حزيران',
  'تموز', 'آب', 'أيلول', 'تشرين الأول', 'تشرين الثاني', 'كانون الأول'];

String number(Object n) => '$n'.replaceAllMapped(RegExp('[0-9]'),
    (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
String gradeName(int grade) => 'الصف ${grades[grade - 1]} الابتدائي';
String dateKey(DateTime date) => date.toIso8601String().substring(0, 10);
String shortDate(DateTime date) => '${number(date.day)} ${months[date.month - 1]}';
String fullDate(DateTime date) => '${shortDate(date)} ${number(date.year)}';
String sessionDate(DateTime? date) => date == null ? 'اليوم والتاريخ ــــــــــ'
    : '${weekdays[date.weekday % 7]}، ${fullDate(date)}';

DateTime? readDate(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
  final date = DateTime.tryParse('${value}T00:00:00Z');
  return date != null && dateKey(date) == value && date.year > 0 ? date : null;
}

Map<String, dynamic> readMap(Object? value) =>
    value is Map<String, dynamic> ? value : const {};
String clipped(Object? value, int max) {
  if (value is! String) return '';
  return String.fromCharCodes(value.runes.take(max));
}

enum DailyStyle {
  explain('شرح ومثال', 0xff2d52a3),
  explore('استكشاف وتفسير', 0xff236a5c),
  verify('حلّ وتحقّق', 0xff824f30);
  const DailyStyle(this.label, this.color);
  final String label;
  final int color;
}

enum Motif { facets, frame, rail, arch, diamond, bands, crest, formal, diagonal, wave }

class PaperStyle {
  const PaperStyle(this.id, this.name, this.motif, this.colors);
  final String id;
  final String name;
  final Motif motif;
  final List<int> colors;
  int get main => colors[0];
  int get deep => colors[1];
  int get accent => colors[2];
  int get fill => colors[3];
  int get light => colors[4];
  int get line => colors[5];
}

const burgundy = [0xff572743, 0xff361629, 0xffb77e66, 0xfff0dce5, 0xfffdf5f7, 0xffddbbc9];
const paperStyles = [
  PaperStyle('burgundy-facets', 'المضلعات العنّابية', Motif.facets, burgundy),
  PaperStyle('burgundy-frame', 'الإطار النحاسي', Motif.frame, burgundy),
  PaperStyle('burgundy-rail', 'الشريط الجانبي', Motif.rail, burgundy),
  PaperStyle('burgundy-arch', 'القوس الوردي', Motif.arch, burgundy),
  PaperStyle('burgundy-diamond', 'المعينات', Motif.diamond, burgundy),
  PaperStyle('burgundy-bands', 'الفواصل الشهرية', Motif.bands, burgundy),
  PaperStyle('burgundy-crest', 'الختم الدائري', Motif.crest, burgundy),
  PaperStyle('burgundy-formal', 'الطابع الرسمي', Motif.formal, burgundy),
  PaperStyle('burgundy-diagonal', 'الخطوط المائلة', Motif.diagonal, burgundy),
  PaperStyle('burgundy-wave', 'الموجة السفلية', Motif.wave, burgundy),
  PaperStyle('sapphire', 'الأزرق الملكي والفضي', Motif.facets,
      [0xff234681, 0xff14274f, 0xffacbed0, 0xffe0e9f8, 0xfff6f9ff, 0xffc4d3e8]),
  PaperStyle('emerald', 'الزمردي والنحاسي', Motif.rail,
      [0xff195341, 0xff132f2b, 0xffb58062, 0xffdaeee4, 0xfff3faf6, 0xffb8d4c6]),
  PaperStyle('lilac', 'البنفسجي والليلكي', Motif.arch,
      [0xff583e78, 0xff312242, 0xffa58bc1, 0xffede3f7, 0xfffaf6fe, 0xffd6c2e9]),
  PaperStyle('petrol', 'البترولي والنعناعي', Motif.crest,
      [0xff1c535b, 0xff14333b, 0xff81bfb2, 0xffdaeeeb, 0xfff2faf8, 0xffb9d8d1]),
  PaperStyle('amber', 'العسلي والرملي', Motif.bands,
      [0xff744619, 0xff492c17, 0xffbe8953, 0xfff7e7c9, 0xfffff9ef, 0xffe5cb9e]),
  PaperStyle('coral', 'المرجاني والطيني', Motif.wave,
      [0xff883e39, 0xff552922, 0xffcd9176, 0xfff7dfd8, 0xfffff6f2, 0xffe4bdb0]),
];

class Lesson {
  Lesson(this.data);
  final Map<String, dynamic> data;
  String text(String key) => (data[key] as String?)?.trim() ?? '';
  String get id => text('id');
  String get title => text('title');
  String get kind => text('kind');
  String get chapterName => text('chapterName');
  int get grade => data['grade'] as int;
  int get chapter => data['chapter'] as int;
  int get book => data['book'] as int? ?? 0;
  int get record => data['record'] as int? ?? 0;
  int get index => data['lesson'] as int? ?? 0;
}

class Catalog {
  Catalog(this.lessons, this.content)
    : byId = {for (final lesson in lessons) lesson.id: lesson},
      byGrade = {for (var g = 1; g <= 6; g++) g: lessons.where((l) => l.grade == g).toList()};
  final List<Lesson> lessons;
  final Map<String, dynamic> content;
  final Map<String, Lesson> byId;
  final Map<int, List<Lesson>> byGrade;

  static Future<Catalog> load() async {
    final files = await Future.wait([
      rootBundle.loadString('assets/catalog.json'),
      rootBundle.loadString('assets/daily_content.json'),
    ]);
    return Catalog((jsonDecode(files.first) as List).map((r) => Lesson(readMap(r))).toList(),
        readMap(jsonDecode(files.last)));
  }

  List<Lesson> inGrade(int grade) => byGrade[grade]!;
  List<Lesson> inChapter(int grade, int chapter) =>
      inGrade(grade).where((l) => l.chapter == chapter).toList();
  Map<int, String> chapters(int grade) =>
      {for (final l in inGrade(grade)) l.chapter: l.chapterName};
  Lesson defaultLesson(int grade, int chapter) {
    final choices = inChapter(grade, chapter);
    return choices.firstWhere((l) => l.kind == 'درس', orElse: () => choices.first);
  }
}


typedef PaperMargins = ({int top, int right, int bottom, int left});

const noPaperMargins = (top: 0, right: 0, bottom: 0, left: 0);
const maxPaperMargin = 25;

PaperMargins uniformPaperMargins(int mm) => (top: mm, right: mm, bottom: mm, left: mm);

PaperMargins readPaperMargins(Object? raw) {
  final values = readMap(raw);
  int side(String key) {
    final mm = values[key];
    return mm is int ? mm.clamp(0, maxPaperMargin).toInt() : 0;
  }
  return (top: side('top'), right: side('right'), bottom: side('bottom'), left: side('left'));
}

extension PaperMarginsJson on PaperMargins {
  Map<String, int> toJson() => {'top': top, 'right': right, 'bottom': bottom, 'left': left};
}

class DailySettings {
  DailySettings(Catalog catalog, [Map<String, dynamic> raw = const {}])
    : lesson = catalog.byId[raw['id']] ?? catalog.byId['1.1.1']!,
      date = readDate(raw['date']) ?? readDate(dateKey(DateTime.now()))!,
      secondDate = readDate(raw['secondDate']),
      teacher = clipped(raw['teacher'], 80),
      group = clipped(raw['group'], 40),
      style = DailyStyle.values.where((s) => s.name == raw['style']).firstOrNull,
      count = [1, 3, 6].contains(raw['count']) ? raw['count'] as int : 1,
      margins = readPaperMargins(raw['margins']);

  Lesson lesson;
  DateTime date;
  DateTime? secondDate;
  String teacher;
  String group;
  DailyStyle? style;
  int count;
  PaperMargins margins;
  Map<String, Object> toJson() => {
    'grade': lesson.grade, 'chapter': lesson.chapter, 'id': lesson.id,
    'date': dateKey(date), 'secondDate': secondDate == null ? '' : dateKey(secondDate!),
    'teacher': teacher, 'group': group, 'style': style?.name ?? 'mixed', 'count': count,
    'margins': margins.toJson(),
  };
}

class SchoolBreak {
  SchoolBreak({this.name = '', this.start, this.end});
  SchoolBreak.fromJson(Map<String, dynamic> raw)
    : name = clipped(raw['name'], 60), start = readDate(raw['start']), end = readDate(raw['end']);
  String name;
  DateTime? start;
  DateTime? end;
  Map<String, String> toJson() => {
    'name': name, 'start': start == null ? '' : dateKey(start!),
    'end': end == null ? '' : dateKey(end!),
  };
}

class AnnualSettings {
  AnnualSettings([Map<String, dynamic> raw = const {}])
    : grade = raw['grade'] is int && (raw['grade'] as int) >= 1 && (raw['grade'] as int) <= 6
          ? raw['grade'] as int : 1,
      start = readDate(raw['start']), end = readDate(raw['end']),
      days = raw['days'] is List
          ? (raw['days'] as List).whereType<int>().where((d) => d >= 0 && d < 7).toSet()
          : {0, 1, 2, 3, 4},
      breaks = raw['breaks'] is List
          ? (raw['breaks'] as List).whereType<Map<String, dynamic>>().take(40).map(SchoolBreak.fromJson).toList()
          : [],
      paper = paperStyles.firstWhere((p) => p.id == raw['paperStyle'], orElse: () => paperStyles.first),
      margins = readPaperMargins(raw['margins']);
  int grade;
  DateTime? start;
  DateTime? end;
  final Set<int> days;
  final List<SchoolBreak> breaks;
  PaperStyle paper;
  PaperMargins margins;
  Map<String, Object> toJson() => {
    'grade': grade, 'start': start == null ? '' : dateKey(start!),
    'end': end == null ? '' : dateKey(end!), 'days': days.toList()..sort(),
    'breaks': breaks.map((b) => b.toJson()).toList(), 'paperStyle': paper.id,
    'margins': margins.toJson(),
  };
}

class PlanStore {
  PlanStore(this.daily, this.annual, this.generated);
  static const channel = MethodChannel('iq.school.khattati.plan/state');
  final DailySettings daily;
  final AnnualSettings annual;
  bool generated;
  Future<void> _queue = Future.value();

  static Future<PlanStore> load(Catalog catalog) async {
    Map<String, dynamic> data = const {};
    try {
      final saved = await channel.invokeMethod<String>('read');
      if (saved != null) data = readMap(jsonDecode(saved));
    } on MissingPluginException {
      // The settings channel is provided by the Android host.
    } on FormatException {
      // A damaged preferences value falls back to the default settings.
    }
    return PlanStore(DailySettings(catalog, readMap(data['daily'])),
        AnnualSettings(readMap(data['annual'])), data['generated'] == true);
  }

  Future<void> save() {
    final snapshot = jsonEncode({'daily': daily.toJson(), 'annual': annual.toJson(),
      'generated': generated});
    final write = _queue.then((_) => channel.invokeMethod<void>('write', snapshot));
    _queue = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }
}

typedef Assignment = ({Lesson lesson, DateTime date});

class PlanWeek {
  PlanWeek(this.first) : last = first;
  final DateTime first;
  DateTime last;
  int days = 0;
  final List<Assignment> items = [];
  final Set<String> breaks = {};
  String get range => first == last ? shortDate(first) : '${shortDate(first)} – ${shortDate(last)}';
  String get emptyLabel => days > 0 ? 'أيام متاحة للمراجعة والتعويض' : 'لا توجد حصص في هذه الأيام';
}

class AnnualPlan {
  AnnualPlan(this.grade, this.start, this.end, this.months, this.available, this.count, this.sample);
  final int grade;
  final DateTime start;
  final DateTime end;
  final Map<DateTime, List<PlanWeek>> months;
  final int available;
  final int count;
  final bool sample;

  static AnnualPlan example(int grade, Catalog catalog) => distribute(
    AnnualSettings({'grade': grade, 'start': '2026-10-01', 'end': '2027-04-30',
      'breaks': [{'start': '2027-01-24', 'end': '2027-02-04', 'name': 'امتحانات وعطلة نصف السنة'}]}),
    catalog, sample: true);

  static AnnualPlan distribute(AnnualSettings input, Catalog catalog, {bool sample = false}) {
    final start = input.start, end = input.end;
    if (start == null || end == null) throw const FormatException('حدّد تاريخ بداية الدوام ونهايته.');
    if (end.isBefore(start)) throw const FormatException('تاريخ نهاية الدوام يجب أن يكون في تاريخ البداية أو بعده.');
    if (end.difference(start).inDays > 370) throw const FormatException('اختر تواريخ تقع ضمن عام دراسي واحد.');
    if (input.days.isEmpty) throw const FormatException('اختر يومًا واحدًا على الأقل من أيام تدريس الرياضيات.');
    final breaks = input.breaks.where((b) => b.start != null || b.end != null || b.name.trim().isNotEmpty);
    for (final holiday in breaks) {
      final from = holiday.start, to = holiday.end;
      if (from == null || to == null || to.isBefore(from)) {
        throw const FormatException('أكمل تاريخَي كل عطلة أو فترة امتحان وتأكد من ترتيبهما.');
      }
      if (to.isBefore(start) || from.isAfter(end)) {
        throw const FormatException('اختر فترة عطلة أو امتحان تتقاطع مع أيام الدوام.');
      }
    }
    final grouped = <DateTime, Map<DateTime, PlanWeek>>{};
    final available = <({DateTime date, PlanWeek week})>[];
    for (var date = start; !date.isAfter(end); date = date.add(const Duration(days: 1))) {
      final weekday = date.weekday % 7;
      final month = grouped.putIfAbsent(DateTime.utc(date.year, date.month), () => {});
      final weekStart = date.subtract(Duration(days: weekday));
      final week = month.putIfAbsent(weekStart, () => PlanWeek(date));
      week.last = date;
      if (!input.days.contains(weekday)) continue;
      final excluded = breaks.where((b) => !date.isBefore(b.start!) && !date.isAfter(b.end!));
      if (excluded.isEmpty) {
        available.add((date: date, week: week));
        week.days++;
      } else {
        week.breaks.addAll(excluded.map((b) => b.name.trim().isEmpty ? 'فترة مستثناة' : b.name.trim()));
      }
    }
    final lessons = catalog.inGrade(input.grade);
    if (available.length < lessons.length) {
      throw FormatException('أيام التدريس المتاحة ${number(available.length)}، وعدد الموضوعات ${number(lessons.length)}. مدّد المدة أو أضف أيام تدريس.');
    }
    for (var i = 0; i < lessons.length; i++) {
      final slot = available[(2 * i + 1) * available.length ~/ (2 * lessons.length)];
      slot.week.items.add((lesson: lessons[i], date: slot.date));
    }
    return AnnualPlan(input.grade, start, end,
        grouped.map((m, weeks) => MapEntry(m, weeks.values.toList())),
        available.length, lessons.length, sample);
  }
}

import 'dart:convert';

import 'package:flutter/services.dart';

const grades = ['الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس'];
const weekdays = ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'];
const months = [
  'كانون الثاني',
  'شباط',
  'آذار',
  'نيسان',
  'أيار',
  'حزيران',
  'تموز',
  'آب',
  'أيلول',
  'تشرين الأول',
  'تشرين الثاني',
  'كانون الأول',
];

String number(Object n) => '$n'.replaceAllMapped(RegExp('[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
String gradeName(int grade) => 'الصف ${grades[grade - 1]} الابتدائي';
String dateKey(DateTime date) => date.toIso8601String().substring(0, 10);
String shortDate(DateTime date) => '${number(date.day)} ${months[date.month - 1]}';
String fullDate(DateTime date) => '${shortDate(date)} ${number(date.year)}';
String sessionDate(DateTime? date) =>
    date == null ? 'اليوم والتاريخ ــــــــــ' : '${weekdays[date.weekday % 7]}، ${fullDate(date)}';

DateTime? readDate(Object? value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
  final date = DateTime.tryParse('${value}T00:00:00Z');
  return date != null && dateKey(date) == value && date.year > 0 ? date : null;
}

Map<String, dynamic> readMap(Object? value) => value is Map<String, dynamic> ? value : const {};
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

enum Motif {
  facets,
  frame,
  rail,
  arch,
  diamond,
  bands,
  crest,
  formal,
  diagonal,
  wave,
  tide,
  jasmine,
  orbits,
  arabesque,
  peaks,
  olive,
  fan,
  flights,
  dunes,
  compass,
  peacock,
  sakura,
  aurora,
  mosaic,
  lotus,
  folio;

  bool get illustrated => index >= Motif.tide.index && this != Motif.folio;
}

class PaperStyle {
  const PaperStyle(this.id, this.name, this.motif, this.colors);
  final String id;
  final String name;
  final Motif motif;
  final List<int> colors;
  bool get fullWidth => motif == Motif.folio;
  String get artwork => 'assets/folio/$id.webp';
  String thumbnail(bool daily) => 'assets/gallery/${daily ? "day" : "year"}-$id.webp';
  int get main => colors[0];
  int get deep => colors[1];
  int get accent => colors[2];
  int get fill => colors[3];
  int get light => colors[4];
  int get line => colors[5];
}

const burgundy = [0xff572743, 0xff361629, 0xffb77e66, 0xfff0dce5, 0xfffdf5f7, 0xffddbbc9];
const paperStyles = [
  PaperStyle('diwan', 'ديوان الذهب', Motif.folio, [
    0xff745336,
    0xff392620,
    0xffedc773,
    0xfff4e8d3,
    0xfffcf8f1,
    0xffdbcaaf,
  ]),
  PaperStyle('jade', 'الكتاب الزمردي', Motif.folio, [
    0xff116149,
    0xff073e37,
    0xffdcb871,
    0xffe1f1e8,
    0xfff5fbf8,
    0xffb9d8ca,
  ]),
  PaperStyle('river', 'أمواج دجلة', Motif.folio, [
    0xff106b8c,
    0xff0a355e,
    0xff62d3d7,
    0xffd9f0f5,
    0xfff3fbfd,
    0xffb0d6e1,
  ]),
  PaperStyle('velvet', 'المخمل الملكي', Motif.folio, [
    0xff882e4c,
    0xff49162d,
    0xffecb482,
    0xfff9e4e8,
    0xfffff8f9,
    0xffe9beca,
  ]),
  PaperStyle('portico', 'رواق الأندلس', Motif.folio, [
    0xff29478c,
    0xff0e1c46,
    0xfff1c178,
    0xffe6ecfa,
    0xfff5f8ff,
    0xffb8c8e9,
  ]),
  PaperStyle('orchid', 'بساتين البنفسج', Motif.folio, [
    0xff773f87,
    0xff3c1a50,
    0xfff0b1da,
    0xfff3e2f4,
    0xfffff8ff,
    0xffdec0df,
  ]),
  PaperStyle('atlas', 'جبال الشمال', Motif.folio, [
    0xff1c625f,
    0xff11384f,
    0xfff0b65e,
    0xffdcefed,
    0xfff4fafb,
    0xffb9d8d6,
  ]),
  PaperStyle('silk', 'حرير الياقوت', Motif.folio, [
    0xff8c376c,
    0xff3d2259,
    0xfff79b94,
    0xfff9e4f1,
    0xfffdf7fa,
    0xffe1bcd0,
  ]),
  PaperStyle('sunset', 'شمس الرافدين', Motif.folio, [
    0xffad4a2c,
    0xff762939,
    0xffffce7a,
    0xfffde8d9,
    0xfffff8f3,
    0xfff1cbb9,
  ]),
  PaperStyle('terrace', 'نخيل البصرة', Motif.folio, [
    0xff476534,
    0xff183c30,
    0xffdbb973,
    0xffe9efda,
    0xfff8faf3,
    0xffc4d3af,
  ]),
  PaperStyle('spectrum', 'زجاج ملوّن', Motif.folio, [
    0xff355791,
    0xff152958,
    0xff83d7ed,
    0xffe2edfc,
    0xfff6faff,
    0xffbdd1ed,
  ]),
  PaperStyle('nocturne', 'ليلة قمرية', Motif.folio, [
    0xff443f91,
    0xff14163f,
    0xfffad684,
    0xffe9e8fa,
    0xfff8f7ff,
    0xffccc8ec,
  ]),
  PaperStyle('filigree', 'خيوط الفيروز', Motif.folio, [
    0xff067878,
    0xff043f53,
    0xffa7e4d0,
    0xffd8f4ef,
    0xfff4fcfa,
    0xffb4ded9,
  ]),
  PaperStyle('palace', 'قصر النحاس', Motif.folio, [
    0xff8f5227,
    0xff422537,
    0xfff9c88a,
    0xfff7e6d5,
    0xfffdf8f3,
    0xffe0c4a6,
  ]),
  PaperStyle('sapphireInk', 'الحبر والفضة', Motif.folio, [
    0xff365478,
    0xff192537,
    0xffc5d9e6,
    0xffe7eef6,
    0xfff8fbfd,
    0xffbfcedd,
  ]),
  PaperStyle('pomegranate', 'زهر الرمان', Motif.folio, [
    0xffaa3544,
    0xff651e35,
    0xffffbd81,
    0xfffde6e5,
    0xfffff7f6,
    0xffedbdc3,
  ]),
  PaperStyle('tide', 'مدّ المحيط', Motif.tide, [
    0xff115ba0,
    0xff10336d,
    0xff1fc9c3,
    0xffd9eff9,
    0xfff4fbff,
    0xffb1d9ed,
  ]),
  PaperStyle('jasmine', 'بستان الياسمين', Motif.jasmine, [
    0xff953559,
    0xff5c203e,
    0xfff1a848,
    0xfffbe2ec,
    0xfffff7fa,
    0xffedbfd2,
  ]),
  PaperStyle('orbits', 'مدارات النجوم', Motif.orbits, [
    0xff42328e,
    0xff241c55,
    0xfff9bf4c,
    0xffe6e3fc,
    0xfff8f7ff,
    0xffcbc5eb,
  ]),
  PaperStyle('arabesque', 'نجمة بغداد', Motif.arabesque, [
    0xff146165,
    0xff0d3945,
    0xffdba44e,
    0xffd7efea,
    0xfff1faf9,
    0xffaaced1,
  ]),
  PaperStyle('peaks', 'قمم الفجر', Motif.peaks, [
    0xff325989,
    0xff1e3056,
    0xfff08d68,
    0xffdeebf6,
    0xfff6faff,
    0xffb7cce3,
  ]),
  PaperStyle('olive', 'أغصان الزيتون', Motif.olive, [
    0xff37663a,
    0xff24472b,
    0xffb9ae5c,
    0xffe7f0d5,
    0xfff7fbf1,
    0xffc5d3ac,
  ]),
  PaperStyle('fan', 'مروحة الأندلس', Motif.fan, [
    0xff86472b,
    0xff532645,
    0xffe7b26c,
    0xfff8e7d9,
    0xfffff8f0,
    0xffe4c6ad,
  ]),
  PaperStyle('flights', 'طائرة ورقية', Motif.flights, [
    0xff126498,
    0xff104275,
    0xfff16a53,
    0xffdff1fa,
    0xfff6fbfd,
    0xffb5d7e8,
  ]),
  PaperStyle('dunes', 'كثبان الغروب', Motif.dunes, [
    0xffad482b,
    0xff713420,
    0xfffdb044,
    0xfffde8d4,
    0xfffff9f3,
    0xfff4cda6,
  ]),
  PaperStyle('compass', 'هندسة ورسوم', Motif.compass, [
    0xff234cb3,
    0xff173578,
    0xff16aaa7,
    0xffe3edff,
    0xfff6f9ff,
    0xffb6cef1,
  ]),
  PaperStyle('peacock', 'ريش الطاووس', Motif.peacock, [
    0xff12675e,
    0xff10395d,
    0xff50c5ab,
    0xffdaf1f1,
    0xfff2fafa,
    0xffb6dadd,
  ]),
  PaperStyle('sakura', 'زهر الكرز', Motif.sakura, [
    0xffa23554,
    0xff6f213e,
    0xfff18d99,
    0xfffce4ed,
    0xfffff7f9,
    0xfff2bdd0,
  ]),
  PaperStyle('aurora', 'الشفق القطبي', Motif.aurora, [
    0xff4534ad,
    0xff252165,
    0xff4ad4bc,
    0xffe6e6fc,
    0xfff8f8ff,
    0xffc9c0fa,
  ]),
  PaperStyle('mosaic', 'فسيفساء ملوّنة', Motif.mosaic, [
    0xff11688a,
    0xff134259,
    0xfff9ad3f,
    0xffdcf0f4,
    0xfff5fcfd,
    0xffb4d9e0,
  ]),
  PaperStyle('lotus', 'لوتس البنفسج', Motif.lotus, [
    0xff6e42a0,
    0xff422968,
    0xffd699de,
    0xffefe4f8,
    0xfffbf6ff,
    0xffd7c2e9,
  ]),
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
  PaperStyle('sapphire', 'الأزرق الملكي والفضي', Motif.facets, [
    0xff234681,
    0xff14274f,
    0xffacbed0,
    0xffe0e9f8,
    0xfff6f9ff,
    0xffc4d3e8,
  ]),
  PaperStyle('emerald', 'الزمردي والنحاسي', Motif.rail, [
    0xff195341,
    0xff132f2b,
    0xffb58062,
    0xffdaeee4,
    0xfff3faf6,
    0xffb8d4c6,
  ]),
  PaperStyle('lilac', 'البنفسجي والليلكي', Motif.arch, [
    0xff583e78,
    0xff312242,
    0xffa58bc1,
    0xffede3f7,
    0xfffaf6fe,
    0xffd6c2e9,
  ]),
  PaperStyle('petrol', 'البترولي والنعناعي', Motif.crest, [
    0xff1c535b,
    0xff14333b,
    0xff81bfb2,
    0xffdaeeeb,
    0xfff2faf8,
    0xffb9d8d1,
  ]),
  PaperStyle('amber', 'العسلي والرملي', Motif.bands, [
    0xff744619,
    0xff492c17,
    0xffbe8953,
    0xfff7e7c9,
    0xfffff9ef,
    0xffe5cb9e,
  ]),
  PaperStyle('coral', 'المرجاني والطيني', Motif.wave, [
    0xff883e39,
    0xff552922,
    0xffcd9176,
    0xfff7dfd8,
    0xfffff6f2,
    0xffe4bdb0,
  ]),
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
      rootBundle.loadString('assets/book_talk.json'),
    ]);
    return Catalog((jsonDecode(files.first) as List).map((r) => Lesson(readMap(r))).toList(), {
      ...readMap(jsonDecode(files[1])),
      'bookTalk': readMap(jsonDecode(files[2])),
    });
  }

  List<Lesson> inGrade(int grade) => byGrade[grade]!;
  List<Lesson> inChapter(int grade, int chapter) =>
      inGrade(grade).where((l) => l.chapter == chapter).toList();
  Map<int, String> chapters(int grade) => {for (final l in inGrade(grade)) l.chapter: l.chapterName};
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
    : lesson = catalog.byId[raw['id']] ?? catalog.byId['6.1.3']!,
      date = raw['date'] == '' ? null : readDate(raw['date']) ?? readDate(dateKey(DateTime.now())),
      secondDate = readDate(raw['secondDate']),
      teacher = clipped(raw['teacher'], 80),
      group = clipped(raw['group'], 40),
      style = DailyStyle.values.where((s) => s.name == raw['style']).firstOrNull,
      paper = paperStyles.firstWhere((p) => p.id == raw['paperStyle'], orElse: () => paperStyles.first),
      count = [1, 3, 6].contains(raw['count']) ? raw['count'] as int : 1,
      margins = readPaperMargins(raw['margins']);

  Lesson lesson;
  DateTime? date;
  DateTime? secondDate;
  String teacher;
  String group;
  DailyStyle? style;
  PaperStyle paper;
  int count;
  PaperMargins margins;
  Map<String, Object> toJson() => {
    'grade': lesson.grade,
    'chapter': lesson.chapter,
    'id': lesson.id,
    'date': date == null ? '' : dateKey(date!),
    'secondDate': secondDate == null ? '' : dateKey(secondDate!),
    'teacher': teacher,
    'group': group,
    'style': style?.name ?? 'mixed',
    'count': count,
    'paperStyle': paper.id,
    'margins': margins.toJson(),
  };
}

class SchoolBreak {
  SchoolBreak({this.name = '', this.start, this.end});
  SchoolBreak.fromJson(Map<String, dynamic> raw)
    : name = clipped(raw['name'], 60),
      start = readDate(raw['start']),
      end = readDate(raw['end']);
  String name;
  DateTime? start;
  DateTime? end;
  Map<String, String> toJson() => {
    'name': name,
    'start': start == null ? '' : dateKey(start!),
    'end': end == null ? '' : dateKey(end!),
  };
}

class AnnualSettings {
  AnnualSettings([Map<String, dynamic> raw = const {}])
    : grade = raw['grade'] is int && (raw['grade'] as int) >= 1 && (raw['grade'] as int) <= 6
          ? raw['grade'] as int
          : 1,
      start = readDate(raw['start']),
      end = readDate(raw['end']),
      days = raw['days'] is List
          ? (raw['days'] as List).whereType<int>().where((d) => d >= 0 && d < 7).toSet()
          : {0, 1, 2, 3, 4},
      breaks = raw['breaks'] is List
          ? (raw['breaks'] as List)
                .whereType<Map<String, dynamic>>()
                .take(40)
                .map(SchoolBreak.fromJson)
                .toList()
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
    'grade': grade,
    'start': start == null ? '' : dateKey(start!),
    'end': end == null ? '' : dateKey(end!),
    'days': days.toList()..sort(),
    'breaks': breaks.map((b) => b.toJson()).toList(),
    'paperStyle': paper.id,
    'margins': margins.toJson(),
  };
}

class PlanStore {
  PlanStore(this.daily, this.annual, this.generated, {this.dark = false});
  bool dark;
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
    return PlanStore(
      DailySettings(catalog, readMap(data['daily'])),
      AnnualSettings(readMap(data['annual'])),
      data['generated'] == true,
      dark: data['dark'] == true,
    );
  }

  Future<void> save() {
    final snapshot = jsonEncode({
      'daily': daily.toJson(),
      'annual': annual.toJson(),
      'generated': generated,
      'dark': dark,
    });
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
  AnnualPlan(
    this.grade,
    this.start,
    this.end,
    this.months,
    this.available,
    this.count,
    this.sample, {
    this.teacher = "",
  });
  final String teacher;
  final int grade;
  final DateTime start;
  final DateTime end;
  final Map<DateTime, List<PlanWeek>> months;
  final int available;
  final int count;
  final bool sample;

  static AnnualPlan example(int grade, Catalog catalog, {String teacher = ""}) => distribute(
    AnnualSettings({
      'grade': grade,
      'start': '2026-10-01',
      'end': '2027-04-30',
      'breaks': [
        {'start': '2027-01-24', 'end': '2027-02-04', 'name': 'امتحانات وعطلة نصف السنة'},
      ],
    }),
    catalog,
    sample: true,
    teacher: teacher,
  );

  static AnnualPlan distribute(
    AnnualSettings input,
    Catalog catalog, {
    bool sample = false,
    String teacher = "",
  }) {
    final start = input.start, end = input.end;
    if (start == null || end == null) throw const FormatException('حدّد تاريخ بداية الدوام ونهايته.');
    if (end.isBefore(start))
      throw const FormatException('تاريخ نهاية الدوام يجب أن يكون في تاريخ البداية أو بعده.');
    if (end.difference(start).inDays > 370)
      throw const FormatException('اختر تواريخ تقع ضمن عام دراسي واحد.');
    if (input.days.isEmpty)
      throw const FormatException('اختر يومًا واحدًا على الأقل من أيام تدريس الرياضيات.');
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
      throw FormatException(
        'أيام التدريس المتاحة ${number(available.length)}، وعدد الموضوعات ${number(lessons.length)}. مدّد المدة أو أضف أيام تدريس.',
      );
    }
    for (var i = 0; i < lessons.length; i++) {
      final slot = available[(2 * i + 1) * available.length ~/ (2 * lessons.length)];
      slot.week.items.add((lesson: lessons[i], date: slot.date));
    }
    return AnnualPlan(
      input.grade,
      start,
      end,
      grouped.map((m, weeks) => MapEntry(m, weeks.values.toList())),
      available.length,
      lessons.length,
      sample,
      teacher: teacher,
    );
  }
}

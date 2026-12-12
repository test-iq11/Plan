import 'plans.dart';

typedef Entry = ({String label, String text});
Entry entry(String label, String text) => (label: label, text: text);

class DailySheet {
  DailySheet(this.lesson, this.style, DailySettings settings, Catalog catalog)
    : settings = DailySettings(catalog, settings.toJson()) {
    final activity = _activity(lesson, style, catalog.content);
    final worked = _workedExamples(lesson, style, catalog);
    String field(String key) => activity[key] as String? ?? '';
    examples = [
      for (final (i, item) in worked.indexed) entry('مثال محلول ${number(i + 1)}${item.label}', item.text),
    ];
    metadata = [
      entry('الصف', gradeName(lesson.grade)),
      entry('الفصل', lesson.chapterName),
      entry('الدرس', lesson.index > 0 ? number(lesson.index) : lesson.kind),
      entry('الشعبة', settings.group.isEmpty ? 'ــــــــــ' : settings.group),
      entry('المعلم', settings.teacher.isEmpty ? 'ــــــــــ' : settings.teacher),
      if (lesson.book > 0) entry('صفحات الكتاب', lesson.id == '6.1.3' ? '١٤ إلى ١٦' : number(lesson.book)),
      if (lesson.record > 0) entry('صفحة السجل', number(lesson.record)),
    ];
    foundations = [
      entry('نتاجات التعلّم', field('goal')),
      entry('فكرة الدرس', field('idea')),
      entry('المواد والوسائل', field('materials')),
      entry('المفردات', field('vocabulary')),
    ];
    warm = entry('التهيئة', field('warm'));
    teaching = [
      entry('أتعلّم', field('learn')),
      ...examples,
      entry('أتأكّد', _checkExercise(lesson, catalog, worked, field('check'))),
      entry('أتحدّث', field('talk')),
      entry('إعادة التعليم', field('reteach')),
      entry('الواجب البيتي', field('homework')),
    ];
    practice = [
      entry('تدقيق الواجب البيتي', field('checkHomework')),
      entry('إعادة التعلّم', field('recover')),
      entry('أحلّ', field('solve')),
      entry('أفكّر', field('think')),
      entry('التقويم', field('assessment')),
      entry('التوسعة', field('extension')),
    ];
  }
  final Lesson lesson;
  final DailyStyle style;
  final DailySettings settings;
  late final List<Entry> metadata, foundations, examples, teaching, practice;
  late final Entry warm;

  static List<DailySheet> build(
    DailySettings settings,
    Catalog catalog, {
    bool samples = false,
    bool allTopics = false,
  }) {
    if (samples) {
      return [for (final style in DailyStyle.values) DailySheet(settings.lesson, style, settings, catalog)];
    }
    final lessons = catalog.inGrade(settings.lesson.grade);
    // A whole course has no single teaching date. Keep the teacher's active dates intact.
    final copy = allTopics
        ? (DailySettings(catalog, settings.toJson())
            ..date = null
            ..secondDate = null)
        : settings;
    final start = allTopics ? 0 : lessons.indexOf(settings.lesson);
    final count = allTopics ? lessons.length : settings.count;
    return [
      for (final (offset, lesson) in lessons.skip(start).take(count).indexed)
        DailySheet(
          lesson,
          settings.style ?? DailyStyle.values[(start + offset - 1) % DailyStyle.values.length],
          copy,
          catalog,
        ),
    ];
  }
}

Map<String, dynamic> _activity(Lesson lesson, DailyStyle style, Map<String, dynamic> content) {
  if (lesson.id == '6.1.3') return readMap(readMap(content['integerAddition'])[style.name]);
  const goals = {
    'تمهيد': 'استطلاع المهارات السابقة قبل تدريس موضوعات الفصل.',
    'مراجعة الفصل': 'مراجعة مهارات الفصل وتفسير خطوات الحل.',
    'اختبار الفصل': 'التحقق من تمكن التلاميذ من مهارات الفصل ورصد ما يحتاج إلى معالجة.',
    'إثراء': 'تطبيق مهارة الفصل في مسألة أو موقف إضافي.',
  };
  final activities = readMap(content['activities']);
  final flow = readMap(activities[lesson.text('domain')] ?? activities['problem']);
  final assessment = lesson.text('assessment').split('\n').where((line) => line.trim().isNotEmpty);
  final check = lesson.text('practice').isNotEmpty ? lesson.text('practice') : assessment.first;
  final solve = assessment.skip(1).where((value) => value != check).firstOrNull;
  final title = lesson.title;
  String text(String key, String fallback) => lesson.text(key).isEmpty ? fallback : lesson.text(key);
  return {
    'goal': text('goal', goals[lesson.kind] ?? 'تطبيق فكرة درس «$title» في تمرين مناسب.'),
    'idea': text('idea', lesson.chapterName),
    'materials': text('materials', 'السبورة ودفتر التلميذ، مع الوسيلة المناسبة للنشاط.'),
    'vocabulary': text('vocab', lesson.chapterName),
    'warm': flow['warm'],
    'learn': lesson.kind == 'درس'
        ? 'أعرض طريقة الحل في درس «$title»، ثم أناقش خطوات المثالين.'
        : 'أوضّح طريقة التعامل مع نشاط «$title» في فصل «${lesson.chapterName}» وأراجع المهارة المستعملة.',
    'check': check,
    'talk': flow['talk'],
    'reteach': flow['recover'],
    'homework': 'يحلّ التلميذ تمرينين غير محلولين من «$title»، ويكتب خطوات الحل أو يمثّلها بالرسم.',
    'checkHomework': 'أختار حلّين من الواجب للمناقشة وأطلب تحديد موضع الخطأ أو تفسير الخطوة الصحيحة.',
    'recover': 'أعمل مع المتعثرين على خطوة واحدة من الواجب في «$title»، ثم أطلب تطبيقها في تمرين جديد.',
    'solve': solve ?? 'يحل التلاميذ تمرينًا جديدًا من «$title» في دفاترهم، ثم يراجع كل ثنائي خطوات الحل.',
    'think': flow['think'],
    'assessment': text(
      'assessment',
      'أطلب حل تمرين قصير مستقل من المهارة نفسها، مع تفسير خطوة واحدة في الحل.',
    ),
    'extension': lesson.text('example').isEmpty
        ? lesson.text('extension')
        : _transfer(lesson.text('domain'), style),
  };
}

// Only worked material belongs in the explanation. The practice exercise is
// reserved for أتأكّد, even when the teacher changes the teaching model.
List<Entry> _workedExamples(Lesson lesson, DailyStyle style, Catalog catalog) {
  if (lesson.id == '6.1.3') {
    final material = readMap(catalog.content['integerAddition']);
    Entry worked(DailyStyle model) {
      final source = readMap(material[model.name])['example'] as List;
      final page = switch (model) {
        DailyStyle.explain => '  ص ١٤',
        DailyStyle.explore => '  ص ١٥',
        DailyStyle.verify => '  ص ١٤',
      };
      return entry(page, source[1] as String);
    }

    return [worked(style), worked(style == DailyStyle.explore ? DailyStyle.explain : DailyStyle.explore)];
  }
  if (lesson.text('example').isEmpty) {
    // Chapter introductions, reviews and tests have no standalone worked pair.
    final topics = catalog
        .inChapter(lesson.grade, lesson.chapter)
        .where((l) => l.text('example').isNotEmpty)
        .toList();
    final start = switch (lesson.kind) {
      'تمهيد' => 0,
      'مراجعة الفصل' => topics.length ~/ 2,
      _ => topics.length - 1,
    };
    final results = <Entry>[];
    final seen = <String>{};
    for (final key in ['example', 'extension']) {
      for (var i = 0; i < topics.length; i++) {
        final value = topics[(start + style.index + i) % topics.length].text(key);
        if (value.isNotEmpty && seen.add(_taskKey(value))) results.add(entry('', value));
        if (results.length == 2) return results;
      }
    }
    throw StateError('Missing chapter examples for ${lesson.id}');
  }
  final direct = entry('', lesson.text('example'));
  // These applied problems include the solution, not just the question.
  final applied = entry('', lesson.text('extension'));
  return switch (style) {
    DailyStyle.explain => [direct, applied],
    DailyStyle.explore => [applied, direct],
    DailyStyle.verify => [entry('', '${direct.text} أُبيّن كيف أتحقّق من النتيجة.'), applied],
  };
}

// When the solved application is used in the explanation, ask for a new
// application at the end rather than printing the solved one a second time.
String _transfer(String domain, DailyStyle style) {
  final task = switch (domain) {
    'geometry' => 'أطلب تغيير أحد أبعاد الشكل أو موضعه وبيان ما يتغيّر وما يبقى ثابتاً.',
    'place' => 'أطلب تبديل موقع رقمين في أحد الأعداد وشرح أثر ذلك في قيمة العدد.',
    'measure' => 'أطلب تطبيق طريقة القياس على موقف من الصف وذكر وحدة القياس المناسبة.',
    'fraction' => 'أطلب تمثيل كسر آخر برسم ثم تفسير ما يمثله كل جزء منه.',
    'pattern' => 'أطلب تكوين نمط جديد وإخفاء عنصر منه ليكتشفه زميل ويشرح القاعدة.',
    'data' => 'أطلب تغيير قيمة واحدة في البيانات وشرح أثرها في النتيجة.',
    'problem' => 'أطلب تغيير معطى واحد في المسألة وحلّها من جديد مع توضيح الخطة.',
    _ => 'أطلب تكوين مسألة جديدة من فكرة الدرس وتوضيح الحل برسم أو بأعداد مناسبة.',
  };
  return switch (style) {
    DailyStyle.explain => task,
    DailyStyle.explore => '$task يقارن التلميذ طريقته بطريقة زميله.',
    DailyStyle.verify => '$task يبيّن التلميذ كيف تحقّق من إجابته.',
  };
}

// A chapter assessment may ask about the very same quantities as a worked
// example in a lesson. Prefer a separate exercise from that chapter.
String _checkExercise(Lesson lesson, Catalog catalog, List<Entry> worked, String check) {
  final used = worked.map((e) => _taskKey(e.text)).toSet();
  bool eligible(String v) => v.isNotEmpty && !used.contains(_taskKey(v));
  if (lesson.text('example').isNotEmpty && eligible(check)) return check;
  final topics = catalog
      .inChapter(lesson.grade, lesson.chapter)
      .where((l) => l.text('practice').isNotEmpty)
      .toList();
  final offset = switch (lesson.kind) {
    'تمهيد' => 0,
    'مراجعة الفصل' => topics.length ~/ 2,
    _ => topics.length - 1,
  };
  for (var i = 0; i < topics.length; i++) {
    final exercise = topics[(offset + i) % topics.length].text('practice');
    if (eligible(exercise)) return exercise;
  }
  return lesson.text('assessment').split('\n').firstWhere(eligible);
}

final _quantities = RegExp(r'[−+]?[٠-٩0-9]+(?:٫[٠-٩0-9]+)?');
final _nonLetters = RegExp(r'[^ء-ي٠-٩0-9]');
String _taskKey(String text) {
  final inputs = _quantities.allMatches(text).map((m) => m[0]!).take(2).toList();
  if (inputs.length == 2) return (inputs..sort()).join('/');
  return text.split('؟').first.replaceAll(_nonLetters, '');
}

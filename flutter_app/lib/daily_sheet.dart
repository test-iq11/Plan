import 'plans.dart';

typedef Entry = ({String label, String text});
Entry entry(String label, String text) => (label: label, text: text);

class DailySheet {
  DailySheet(this.lesson, this.style, DailySettings settings, Catalog catalog)
    : settings = DailySettings(catalog, settings.toJson()) {
    final activity = _activity(lesson, style, catalog.content);
    String field(String key) => activity[key] as String? ?? '';
    final example = activity['example'] as List;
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
      entry(example[0] as String, example[1] as String),
      entry('أتأكّد', field('check')),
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
  late final List<Entry> metadata, foundations, teaching, practice;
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
  const keys = {
    DailyStyle.explain: ['example', 'practice', 'assessment'],
    DailyStyle.explore: ['practice', 'extension', 'example', 'assessment'],
    DailyStyle.verify: ['assessment', 'example', 'practice'],
  };
  const labels = {
    'example': 'مثال محلول',
    'practice': 'مثال من التدريب',
    'assessment': 'مثال من التقويم',
    'extension': 'مثال من التوسعة',
  };
  const goals = {
    'تمهيد': 'استطلاع المهارات السابقة قبل تدريس موضوعات الفصل.',
    'مراجعة الفصل': 'مراجعة مهارات الفصل وتفسير خطوات الحل.',
    'اختبار الفصل': 'التحقق من تمكن التلاميذ من مهارات الفصل ورصد ما يحتاج إلى معالجة.',
    'إثراء': 'تطبيق مهارة الفصل في مسألة أو موقف إضافي.',
  };
  final activities = readMap(content['activities']);
  final flow = readMap(activities[lesson.text('domain')] ?? activities['problem']);
  final assessment = lesson.text('assessment').split('\n').where((line) => line.trim().isNotEmpty);
  final practice = [
    lesson.text('practice'),
    ...assessment.take(1),
    lesson.text('extension'),
  ].firstWhere((text) => text.isNotEmpty, orElse: () => flow['talk'] as String);
  final key = keys[style]!.where((k) => lesson.text(k).isNotEmpty).firstOrNull;
  final example = key == null ? ['مثال تطبيقي', practice] : [labels[key]!, lesson.text(key)];
  final check = practice == example[1]
      ? assessment.firstWhere((line) => line != example[1], orElse: () => flow['talk'] as String)
      : practice;
  final solve = [
    lesson.text('practice'),
    ...assessment.skip(1),
  ].where((value) => value.isNotEmpty && value != check && value != example[1]).firstOrNull;
  final title = lesson.title;
  String text(String key, String fallback) => lesson.text(key).isEmpty ? fallback : lesson.text(key);
  return {
    'goal': text('goal', goals[lesson.kind] ?? 'تطبيق فكرة درس «$title» في تمرين مناسب.'),
    'idea': text('idea', lesson.chapterName),
    'materials': text('materials', 'السبورة ودفتر التلميذ، مع الوسيلة المناسبة للنشاط.'),
    'vocabulary': text('vocab', lesson.chapterName),
    'warm': flow['warm'],
    'learn': lesson.kind == 'درس'
        ? 'أعرض طريقة الحل في درس «$title»، ثم أناقش سبب كل خطوة في المثال.'
        : 'أوضّح طريقة التعامل مع نشاط «$title» في فصل «${lesson.chapterName}» وأراجع المهارة المستعملة.',
    'example': example,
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
    'extension': text('extension', 'يعدّ التلميذ مسألة جديدة من فكرة الدرس ويعرض طريقته للتحقق من الحل.'),
  };
}

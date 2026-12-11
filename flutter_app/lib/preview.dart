import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import 'daily_sheet.dart';
import 'paper_gallery.dart';
import 'paper_layout.dart';
import 'paper_margins.dart';
import 'plan_pdf.dart';
import 'plans.dart';


class DailyPreview extends StatefulWidget {
  const DailyPreview({super.key, required this.sheets, required this.onMargins, this.samples = false});
  final List<DailySheet> sheets;
  final bool samples;
  final ValueChanged<PaperMargins> onMargins;

  @override
  State<DailyPreview> createState() => _DailyPreviewState();
}

class _DailyPreviewState extends State<DailyPreview> {
  bool showPaper = true;
  late PaperMargins margins = widget.sheets.first.settings.margins;

  @override
  Widget build(BuildContext context) => _PreviewScaffold(
    title: 'معاينة الخطة اليومية',
    tools: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _PaperMode(showPaper: showPaper, otherLabel: 'المحتوى',
        onChanged: (value) => setState(() => showPaper = value)),
      const SizedBox(height: 8),
      _PdfActions(
        name: 'Khattati-Daily.pdf',
        buildPdf: () => PlanPdf.daily(widget.sheets, margins: margins),
        margins: margins,
        onMargins: (value) {
          setState(() => margins = value);
          widget.onMargins(value);
        },
        caption: widget.samples
            ? 'أمثلة النماذج الثلاثة للدرس المختار'
            : '${number(widget.sheets.length)} من الأوراق الجاهزة للطباعة',
      ),
    ]),
    rows: showPaper ? [
      for (final sheet in widget.sheets)
        for (final page in PaperLayout.daily(sheet, margins: margins)) PaperPageCard(paper: page),
    ]
        : [for (final sheet in widget.sheets) _DailyPaper(sheet: sheet)],
  );
}

class _PaperMode extends StatelessWidget {
  const _PaperMode({required this.showPaper, required this.otherLabel, required this.onChanged});
  final bool showPaper;
  final String otherLabel;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: SegmentedButton<bool>(
      segments: [
        const ButtonSegment(value: true, label: Text('الورقة'), icon: Icon(Icons.description_outlined)),
        ButtonSegment(value: false, label: Text(otherLabel), icon: const Icon(Icons.view_list_outlined)),
      ],
      selected: {showPaper},
      onSelectionChanged: (selection) => onChanged(selection.single),
    ),
  );
}

class AnnualPreview extends StatefulWidget {
  const AnnualPreview({
    super.key, required this.plan, required this.initialStyle, required this.initialMargins,
    required this.onStyle, required this.onMargins,
  });
  final AnnualPlan plan;
  final PaperStyle initialStyle;
  final PaperMargins initialMargins;
  final ValueChanged<PaperStyle> onStyle;
  final ValueChanged<PaperMargins> onMargins;

  @override
  State<AnnualPreview> createState() => _AnnualPreviewState();
}

class _AnnualPreviewState extends State<AnnualPreview> {
  late PaperStyle style = widget.initialStyle;
  late PaperMargins margins = widget.initialMargins;
  bool showPaper = true;
  AnnualPlan get plan => widget.plan;

  @override
  Widget build(BuildContext context) {
    final main = Color(style.main), deep = Color(style.deep);
    return _PreviewScaffold(
      title: 'معاينة الخطة السنوية',
      tools: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        stylePicker(context, style, (selection) {
          setState(() => style = selection);
          widget.onStyle(selection);
        }),
        const SizedBox(height: 8),
        _PaperMode(showPaper: showPaper, otherLabel: 'الجدول',
          onChanged: (value) => setState(() => showPaper = value)),
        const SizedBox(height: 8),
        _PdfActions(
          name: 'Khattati-Annual.pdf',
          buildPdf: () => PlanPdf.annual(plan, style, margins: margins),
          margins: margins,
          onMargins: (value) {
            setState(() => margins = value);
            widget.onMargins(value);
          },
          caption: plan.sample ? 'مثال بتواريخ افتراضية' : 'الخطة السنوية جاهزة للطباعة'),
      ]),
      rows: showPaper
          ? [for (final page in PaperLayout.annual(plan, style, margins: margins)) PaperPageCard(paper: page)]
          : [
        _PaperCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Heading('الخطة السنوية لمادة الرياضيات', gradeName(plan.grade), main),
          Padding(padding: const EdgeInsets.all(14), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Labels(items: [
                entry('بداية الدوام', fullDate(plan.start)), entry('نهاية الدوام', fullDate(plan.end)),
              ], color: main),
              const SizedBox(height: 6),
              Text('${number(plan.count)} موضوعًا موزّعة على ${number(plan.available)} يومًا متاحًا للتدريس',
                style: TextStyle(color: deep, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              const Text('اضغط على موضوع لفتح خطته اليومية.'),
            ],
          )),
        ])),
        for (final month in plan.months.entries) _PaperCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(color: main, padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
              child: Text('${months[month.key.month - 1]} ${number(month.key.year)}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16))),
            for (final (i, week) in month.value.indexed) Container(
              decoration: BoxDecoration(
                color: Color(i.isEven ? style.light : style.fill),
                border: Border(top: BorderSide(color: Color(style.line)))),
              padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(spacing: 10, children: [
                  Text('الأسبوع ${grades[i]}', style: TextStyle(fontWeight: FontWeight.w700, color: deep)),
                  Text(week.range, style: TextStyle(color: deep, fontSize: 12)),
                ]),
                if (week.items.isEmpty && week.breaks.isEmpty)
                  Text(week.emptyLabel, style: TextStyle(color: deep)),
                for (final name in week.breaks)
                  Text(name, style: TextStyle(color: main, fontWeight: FontWeight.w700)),
                for (final item in week.items)
                  ListTile(key: ValueKey(item.lesson.id), contentPadding: EdgeInsets.zero, dense: true,
                    trailing: const Icon(Icons.chevron_left),
                    textColor: deep, iconColor: main,
                    title: Text(item.lesson.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    subtitle: Text('${item.lesson.chapterName} · ${shortDate(item.date)}'),
                    onTap: () => Navigator.pop(context, item)),
              ]),
            ),
          ],
        )),
      ],
    );
  }
}

class _PreviewScaffold extends StatelessWidget {
  const _PreviewScaffold({required this.title, required this.tools, required this.rows});
  final String title;
  final Widget tools;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffeef1f6),
    appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
    body: Directionality(textDirection: TextDirection.rtl, child: Align(
      alignment: Alignment.topCenter, child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 780),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 25),
        itemCount: rows.length + 1,
        separatorBuilder: (_, index) => const SizedBox(height: 12),
        itemBuilder: (_, index) => index == 0 ? tools : rows[index - 1],
      ),
    ))),
  );
}

class _PdfActions extends StatefulWidget {
  const _PdfActions({
    required this.name, required this.buildPdf, required this.caption,
    required this.margins, required this.onMargins,
  });
  final String name;
  final Future<Uint8List> Function() buildPdf;
  final String caption;
  final PaperMargins margins;
  final ValueChanged<PaperMargins> onMargins;
  @override
  State<_PdfActions> createState() => _PdfActionsState();
}

class _PdfActionsState extends State<_PdfActions> {
  bool busy = false;

  Future<void> action({required bool share}) async {
    setState(() => busy = true);
    try {
      final pdf = await widget.buildPdf();
      if (!mounted) return;
      if (share) {
        await Printing.sharePdf(bytes: pdf, filename: widget.name);
      } else {
        await Printing.layoutPdf(
          name: widget.name, format: PlanPdf.fullA4, dynamicLayout: false,
          onLayout: (_) => pdf,
        );
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذّر تجهيز ملف PDF. أعد المحاولة.')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text(widget.caption),
    const SizedBox(height: 6),
    Wrap(spacing: 8, runSpacing: 5, children: [
      PaperMarginButton(margins: widget.margins, onChanged: widget.onMargins),
      FilledButton.icon(onPressed: busy ? null : () => action(share: false),
        icon: const Icon(Icons.print_outlined), label: const Text('طباعة A4')),
      OutlinedButton.icon(onPressed: busy ? null : () => action(share: true),
        icon: const Icon(Icons.picture_as_pdf_outlined), label: const Text('مشاركة PDF')),
    ]),
    if (busy) const LinearProgressIndicator(semanticsLabel: 'تجهيز ملف الطباعة'),
  ]);
}

class _PaperCard extends StatelessWidget {
  const _PaperCard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero, elevation: 0, color: Colors.white, clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: Color(0xffdce3ef))),
    child: child,
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle, this.color);
  final String title, subtitle;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(color: color, padding: const EdgeInsets.all(15),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(subtitle, style: const TextStyle(color: Colors.white, fontSize: 12)),
      Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 21)),
    ]),
  );
}

class _Labels extends StatelessWidget {
  const _Labels({required this.items, required this.color});
  final List<Entry> items;
  final Color color;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 13, runSpacing: 6, children: [
    for (final item in items) Text.rich(TextSpan(children: [
      TextSpan(text: '${item.label}  ', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
      TextSpan(text: item.text),
    ]), style: const TextStyle(fontSize: 12)),
  ]);
}

class _DailyPaper extends StatelessWidget {
  const _DailyPaper({required this.sheet});
  final DailySheet sheet;

  @override
  Widget build(BuildContext context) {
    final color = Color(sheet.style.color);
    return _PaperCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 5),
        child: Column(children: [
          const Text('الخطة اليومية لمادة الرياضيات', style: TextStyle(fontWeight: FontWeight.w700)),
          Text(sheet.lesson.title, textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xff9b392f), fontSize: 19, fontWeight: FontWeight.w700)),
          Text(sheet.style.label, style: TextStyle(color: color)),
        ]),
      ),
      Padding(padding: const EdgeInsets.all(13), child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Labels(items: sheet.metadata, color: color),
          const Divider(height: 20),
          for (final item in sheet.foundations) _step(item, color),
          _session('الحصة الأولى', sessionDate(sheet.settings.date), color),
          _step(sheet.warm, color),
          _phase('التدريس (الشرح والتفسير)', color),
          for (final (i, item) in sheet.teaching.indexed) _step(item, color, highlight: i == 1),
          _session('الحصة الثانية', sessionDate(sheet.settings.secondDate), color),
          _phase('التدريب', color),
          for (final item in sheet.practice) _step(item, color),
        ],
      )),
    ]));
  }

  Widget _session(String title, String subtitle, Color color) => Container(
    margin: const EdgeInsets.only(top: 12, bottom: 7),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    decoration: BoxDecoration(
      border: BorderDirectional(start: BorderSide(width: 3, color: color)),
      color: const Color(0xffe4f1df),
    ),
    child: Wrap(spacing: 10, children: [
      Text(title, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w700)),
      Text(subtitle, style: TextStyle(color: color, fontSize: 13)),
    ]),
  );

  Widget _phase(String title, Color color) => Padding(
    padding: const EdgeInsets.only(top: 7, bottom: 4),
    child: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
  );

  Widget _step(Entry item, Color color, {bool highlight = false}) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 5),
    padding: EdgeInsets.symmetric(vertical: 3, horizontal: highlight ? 8 : 0),
    decoration: highlight ? BoxDecoration(color: color.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(8)) : null,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(item.label, style: TextStyle(color: color, fontWeight: FontWeight.w700)),
      Text(item.text, textAlign: TextAlign.right),
    ]),
  );
}

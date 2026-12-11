import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import 'paper_margins.dart';
import 'plan_controls.dart';
import 'plan_pdf.dart';
import 'plans.dart';

class PaperTools extends StatefulWidget {
  const PaperTools({
    super.key, required this.grade, required this.topicCount, required this.annual,
    required this.margins, required this.onMargins, required this.buildPdf,
    required this.buildCollection, this.onPreview, this.caption,
  });

  final int grade, topicCount;
  final bool annual;
  final PaperMargins margins;
  final ValueChanged<PaperMargins> onMargins;
  final Future<Uint8List> Function() buildPdf;
  final Future<Uint8List> Function(PaperProgress progress) buildCollection;
  final VoidCallback? onPreview;
  final String? caption;

  @override
  State<PaperTools> createState() => _PaperToolsState();
}

class _PaperToolsState extends State<PaperTools> {
  bool busy = false;
  double? fraction;
  String? activity;

  String get kind => widget.annual ? 'Annual' : 'Daily';

  Future<void> work(String label, Future<void> Function() perform) async {
    if (busy) return;
    setState(() {
      busy = true;
      fraction = null;
      activity = label;
    });
    try {
      await perform();
    } on FormatException catch (error) {
      if (mounted) notice(error.message.toString());
    } catch (_) {
      if (mounted) notice('تعذّر تجهيز ملف PDF. أعد المحاولة.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void notice(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message)),
  );

  Future<void> printPaper({bool share = false}) {
    final filename = 'Khattati-$kind.pdf';
    final build = widget.buildPdf;
    return work('جارٍ تجهيز الورقة', () async {
      final pdf = await build();
      if (!mounted) return;
      if (share) {
        await Printing.sharePdf(bytes: pdf, filename: filename);
      } else {
        await Printing.layoutPdf(name: filename, format: PlanPdf.fullA4, dynamicLayout: false,
          onLayout: (_) => pdf);
      }
    });
  }

  Future<void> updateMargins() async {
    final value = await choosePaperMargins(context, widget.margins);
    if (mounted && value != null) widget.onMargins(value);
  }

  Future<void> exportCollection() async {
    if (busy) return;
    final grade = widget.grade;
    final count = widget.topicCount;
    final filename = 'Khattati-$kind-Math-Grade-$grade.pdf';
    final build = widget.buildCollection;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تحميل خطة المادة كاملة'),
        content: Text('الرياضيات / ${gradeName(grade)}\n'
            '${number(count)} موضوعًا بالترتيب في ملف PDF واحد.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton.icon(onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.download_outlined), label: const Text('حفظ PDF')),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    await work('جارٍ تجهيز خطة المادة كاملة', () async {
      final pdf = await build((ready, total) {
        if (!mounted || total == 0) return;
        setState(() {
          fraction = ready / total;
          activity = 'تجهيز الصفحة ${number(ready)} من ${number(total)}';
        });
      });
      if (!mounted) return;
      try {
        if (await PlanPdf.saveFile(pdf, filename) && mounted) notice('تم حفظ ملف خطة المادة.');
      } on MissingPluginException {
        await Printing.sharePdf(bytes: pdf, filename: filename);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final preview = widget.onPreview;
    final outlining = OutlinedButton.styleFrom(
      minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
      foregroundColor: const Color(0xff244588), side: const BorderSide(color: controlLine),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
    );
    return Card(
      margin: EdgeInsets.zero, elevation: 0, color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: controlLine)),
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Row(children: [
            Icon(Icons.description_outlined, color: controlBlue, size: 18),
            SizedBox(width: 7),
            Text('أدوات الورقة', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ]),
          if (widget.caption != null) Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(widget.caption!, style: const TextStyle(color: controlMuted, fontSize: 12)),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('paper-preview-or-share'),
            onPressed: busy ? null : preview ?? () => printPaper(share: true),
            icon: Icon(preview == null ? Icons.picture_as_pdf_outlined : Icons.visibility_outlined, size: 18),
            label: Text(preview == null ? 'مشاركة PDF' : 'معاينة الورقة'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 45), backgroundColor: controlBlue,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ),
          ),
          const SizedBox(height: 7),
          PlanPair(
            first: OutlinedButton.icon(
              onPressed: busy ? null : printPaper,
              icon: const Icon(Icons.print_outlined, size: 17), label: const Text('طباعة'), style: outlining,
            ),
            second: OutlinedButton.icon(
              onPressed: busy ? null : updateMargins,
              icon: const Icon(Icons.fit_screen_outlined, size: 17), label: const Text('الهوامش'), style: outlining,
            ),
          ),
          const SizedBox(height: 7),
          OutlinedButton.icon(
            onPressed: busy ? null : exportCollection,
            icon: const Icon(Icons.download_outlined, size: 18),
            label: const Text('تحميل خطة المادة كاملة'),
            style: outlining.copyWith(
              backgroundColor: const WidgetStatePropertyAll(Color(0xffedf8f3)),
              foregroundColor: const WidgetStatePropertyAll(Color(0xff116756)),
              side: const WidgetStatePropertyAll(BorderSide(color: Color(0xffcfe6db))),
            ),
          ),
          if (busy) ...[
            const SizedBox(height: 7),
            LinearProgressIndicator(value: fraction, semanticsLabel: activity),
            const SizedBox(height: 5),
            Text(activity!, style: const TextStyle(fontSize: 12, color: controlMuted)),
          ],
        ]),
      ),
    );
  }
}

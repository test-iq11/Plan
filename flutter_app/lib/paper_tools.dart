import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import 'paper_margins.dart';

import 'plan_pdf.dart';
import 'plans.dart';

class PaperTools extends StatefulWidget {
  const PaperTools({
    super.key,
    required this.grade,
    required this.topicCount,
    required this.annual,
    required this.margins,
    required this.onMargins,
    required this.buildPdf,
    required this.buildCollection,
    this.onPreview,
    this.caption,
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

  void notice(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  Future<void> printPaper({bool share = false}) {
    final filename = 'Khattati-$kind.pdf';
    final build = widget.buildPdf;
    return work('جارٍ تجهيز الورقة', () async {
      final pdf = await build();
      if (!mounted) return;
      if (share) {
        await Printing.sharePdf(bytes: pdf, filename: filename);
      } else {
        await Printing.layoutPdf(
          name: filename,
          format: PlanPdf.fullA4,
          dynamicLayout: false,
          onLayout: (_) => pdf,
        );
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
        title: Text(widget.annual ? 'تحميل الخطة السنوية كاملة' : 'تحميل خطة المادة كاملة'),
        content: Text(
          'الرياضيات / ${gradeName(grade)}\n'
          '${number(count)} موضوعًا بالترتيب في ملف PDF واحد.'
          "${widget.annual ? '' : '\n\nتبقى خانات اليوم والتاريخ فارغة للحصتين في جميع أوراق الملف. لن تتغيّر تواريخ الدرس الحالي.'}",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.download_outlined),
            label: const Text('حفظ PDF'),
          ),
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

  Future<void> saveSingle() => work('جارٍ تجهيز الملف', () async {
    final name = 'Khattati-$kind-Grade-${widget.grade}.pdf';
    final bytes = await widget.buildPdf();
    if (!mounted) return;
    try {
      if (await PlanPdf.saveFile(bytes, name) && mounted) notice('تم حفظ الملف');
    } on MissingPluginException {
      await Printing.sharePdf(bytes: bytes, filename: name);
    }
  });

  @override
  Widget build(BuildContext context) {
    final preview = widget.onPreview, colors = Theme.of(context).colorScheme;
    Widget action(String text, IconData glyph, VoidCallback tap, {bool main = false}) {
      final visual = FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(glyph, size: 19, color: main ? colors.onPrimary : colors.primary),
            const SizedBox(width: 6),
            Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          ],
        ),
      );
      final layout = main
          ? FilledButton(
              key: const Key('paper-preview-or-share'),
              onPressed: busy ? null : tap,
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
              child: visual,
            )
          : OutlinedButton(
              onPressed: busy ? null : tap,
              style: OutlinedButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.onSurface,
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
              child: visual,
            );
      return Expanded(
        flex: main ? 6 : 5,
        child: SizedBox(height: 51, child: layout),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.caption != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Text(widget.caption!, style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant)),
          ),
        Row(
          children: [
            action(
              preview == null ? 'حفظ PDF' : 'معاينة',
              preview == null ? Icons.file_download_outlined : Icons.visibility_outlined,
              preview ?? saveSingle,
              main: true,
            ),
            const SizedBox(width: 9),
            action('طباعة', Icons.print_outlined, printPaper),
            const SizedBox(width: 9),
            action('الهوامش', Icons.fit_screen_outlined, updateMargins),
          ],
        ),
        if (preview == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: busy ? null : () => printPaper(share: true),
              icon: const Icon(Icons.share_outlined, size: 17),
              label: const Text('مشاركة PDF'),
            ),
          ),
        if (preview != null) const SizedBox(height: 14),
        Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : exportCollection,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xffdbf7f0),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.file_download_outlined, color: Color(0xff087663)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.annual ? 'تحميل الخطة السنوية كاملة' : 'تحميل خطة المادة كاملة',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${number(widget.topicCount)} موضوعًا في ملف PDF واحد',
                          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.download_rounded, size: 21, color: colors.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ),
        if (busy) ...[
          const SizedBox(height: 10),
          LinearProgressIndicator(value: fraction, semanticsLabel: activity),
          const SizedBox(height: 5),
          Text(activity!, style: const TextStyle(fontSize: 12)),
        ],
      ],
    );
  }
}

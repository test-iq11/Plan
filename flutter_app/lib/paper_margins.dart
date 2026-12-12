import 'package:flutter/material.dart';

import 'plans.dart';

Future<PaperMargins?> choosePaperMargins(BuildContext context, PaperMargins current) =>
    showDialog<PaperMargins>(
      context: context,
      builder: (_) => _MarginDialog(initial: current),
    );

class _MarginDialog extends StatefulWidget {
  const _MarginDialog({required this.initial});
  final PaperMargins initial;

  @override
  State<_MarginDialog> createState() => _MarginDialogState();
}

class _MarginDialogState extends State<_MarginDialog> {
  late PaperMargins value = widget.initial;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: AlertDialog(
      title: const Text('هوامش الطباعة'),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 81,
                height: 115,
                margin: const EdgeInsets.only(bottom: 12),
                padding: EdgeInsets.fromLTRB(
                  value.left * .386,
                  value.top * .386,
                  value.right * .386,
                  value.bottom * .386,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  boxShadow: [BoxShadow(color: Color(0x30132b4c), blurRadius: 7)],
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xff295bea)),
                    color: const Color(0xffeaf0ff),
                  ),
                  child: const Icon(Icons.description_outlined, color: Color(0xff7b9bea)),
                ),
              ),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 5,
              children: [
                for (final (label, mm) in [
                  ('بدون هوامش', 0),
                  ('ضيقة ٥ مم', 5),
                  ('قياسية ١٠ مم', 10),
                  ('١٥ مم', 15),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: value == uniformPaperMargins(mm),
                    onSelected: (_) => setState(() => value = uniformPaperMargins(mm)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _side(
              'أعلى',
              value.top,
              (mm) => (top: mm, right: value.right, bottom: value.bottom, left: value.left),
            ),
            _side(
              'أسفل',
              value.bottom,
              (mm) => (top: value.top, right: value.right, bottom: mm, left: value.left),
            ),
            _side(
              'يمين',
              value.right,
              (mm) => (top: value.top, right: mm, bottom: value.bottom, left: value.left),
            ),
            _side(
              'يسار',
              value.left,
              (mm) => (top: value.top, right: value.right, bottom: value.bottom, left: mm),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(context, value), child: const Text('تطبيق')),
      ],
    ),
  );

  Widget _side(String label, int mm, PaperMargins Function(int) change) => Row(
    children: [
      SizedBox(width: 42, child: Text(label)),
      IconButton(
        tooltip: 'تقليل هامش $label',
        onPressed: mm == 0 ? null : () => setState(() => value = change(mm - 1)),
        icon: const Icon(Icons.remove_circle_outline, size: 19),
      ),
      Expanded(child: Text('${number(mm)} مم', textAlign: TextAlign.center)),
      IconButton(
        tooltip: 'زيادة هامش $label',
        onPressed: mm == maxPaperMargin ? null : () => setState(() => value = change(mm + 1)),
        icon: const Icon(Icons.add_circle_outline, size: 19),
      ),
    ],
  );
}

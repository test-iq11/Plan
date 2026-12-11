import 'package:flutter/material.dart';

import 'plans.dart';

class PaperMarginButton extends StatelessWidget {
  const PaperMarginButton({super.key, required this.margins, required this.onChanged});
  final PaperMargins margins;
  final ValueChanged<PaperMargins> onChanged;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.fit_screen_outlined),
    label: const Text('هوامش الطباعة'),
    onPressed: () async {
      final selection = await showDialog<PaperMargins>(context: context,
        builder: (_) => _MarginDialog(initial: margins));
      if (selection != null && context.mounted) onChanged(selection);
    },
  );
}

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
      content: SizedBox(width: 420, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 6, runSpacing: 5, children: [
          for (final (label, mm) in [('بدون هوامش', 0), ('ضيقة ٥ مم', 5), ('قياسية ١٠ مم', 10)])
            ChoiceChip(
              label: Text(label),
              selected: value == uniformPaperMargins(mm),
              onSelected: (_) => setState(() => value = uniformPaperMargins(mm)),
            ),
        ]),
        const SizedBox(height: 12),
        _side('أعلى', value.top, (mm) => (top: mm, right: value.right, bottom: value.bottom, left: value.left)),
        _side('أسفل', value.bottom, (mm) => (top: value.top, right: value.right, bottom: mm, left: value.left)),
        _side('يمين', value.right, (mm) => (top: value.top, right: mm, bottom: value.bottom, left: value.left)),
        _side('يسار', value.left, (mm) => (top: value.top, right: value.right, bottom: value.bottom, left: mm)),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(context, value), child: const Text('تطبيق')),
      ],
    ),
  );

  Widget _side(String label, int mm, PaperMargins Function(int) change) => Row(children: [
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
  ]);
}

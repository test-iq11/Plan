import 'package:flutter/material.dart';

import 'paper_layout.dart';
import 'plans.dart';

class PaperThumbnail extends StatelessWidget {
  const PaperThumbnail({super.key, required this.paper});
  final PlanPaper paper;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: a4.width / a4.height,
    child: ClipRect(child: CustomPaint(painter: PaperPainter(paper))),
  );
}

class PaperPageCard extends StatelessWidget {
  const PaperPageCard({super.key, required this.paper});
  final PlanPaper paper;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 1,
    child: InkWell(
      onTap: () => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) =>
        _ZoomPaper(paper: paper),
      )),
      child: Semantics(
        image: true,
        label: '${paper.title}، الصفحة ${number(paper.page)}، تكبير الورقة',
        child: PaperThumbnail(paper: paper),
      ),
    ),
  );
}

class _ZoomPaper extends StatelessWidget {
  const _ZoomPaper({required this.paper});
  final PlanPaper paper;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffe9edf4),
    appBar: AppBar(title: Text(paper.title)),
    body: InteractiveViewer(
      maxScale: 4,
      child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: PaperThumbnail(paper: paper),
      )),
    ),
  );
}

Widget stylePicker(BuildContext context, PaperStyle style, ValueChanged<PaperStyle> changed) =>
  OutlinedButton.icon(
    onPressed: () async {
      final result = await Navigator.of(context).push<PaperStyle>(MaterialPageRoute(builder: (_) =>
        _Gallery(current: style),
      ));
      if (result != null && context.mounted) changed(result);
    },
    icon: const Icon(Icons.grid_view_rounded),
    label: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('تصاميم الورقة السنوية', style: TextStyle(fontWeight: FontWeight.w700)),
      Text(style.name),
    ]),
    style: OutlinedButton.styleFrom(
      alignment: AlignmentDirectional.centerStart,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
    ),
  );

class _Gallery extends StatefulWidget {
  const _Gallery({required this.current});
  final PaperStyle current;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int filter = 0;

  @override
  Widget build(BuildContext context) {
    final items = paperStyles.where((style) => switch (filter) {
      1 => style.id.startsWith('burgundy-'),
      2 => !style.id.startsWith('burgundy-'),
      _ => true,
    }).toList(growable: false);
    final theme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('تصاميم الورقة السنوية')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 4),
          child: Wrap(
            spacing: 7, runSpacing: 5,
            children: [
              for (final (i, title) in ['الكل', 'العنّابي والنحاسي', 'ألوان إضافية'].indexed)
                ChoiceChip(label: Text(title), selected: filter == i, onSelected: (_) => setState(() => filter = i)),
            ],
          ),
        ),
        Expanded(child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 18),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 218, mainAxisExtent: 254, crossAxisSpacing: 10, mainAxisSpacing: 10,
          ),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final style = items[index];
            final selected = style == widget.current;
            return Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
                side: BorderSide(color: selected ? theme.primary : theme.outlineVariant, width: selected ? 1.5 : 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () async {
                  final accepted = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) =>
                    _StyleDetail(style: style),
                  ));
                  if (accepted == true && context.mounted) Navigator.of(context).pop(style);
                },
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(children: [
                    Expanded(child: Center(child: DecoratedBox(
                      decoration: BoxDecoration(boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: .12), blurRadius: 5),
                      ]),
                      child: PaperThumbnail(paper: PaperLayout.annualSample(style)),
                    ))),
                    const SizedBox(height: 7),
                    Row(children: [
                      Expanded(child: Text(style.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                      if (selected) Icon(Icons.check_circle, color: theme.primary, size: 18),
                    ]),
                  ]),
                ),
              ),
            );
          },
        )),
      ]),
    );
  }
}

class _StyleDetail extends StatelessWidget {
  const _StyleDetail({required this.style});
  final PaperStyle style;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(style.name)),
    body: InteractiveViewer(
      maxScale: 4,
      child: Padding(padding: const EdgeInsets.all(12), child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 660),
        child: PaperThumbnail(paper: PaperLayout.annualSample(style)),
      ))),
    ),
    bottomNavigationBar: SafeArea(child: Padding(
      padding: const EdgeInsets.all(12),
      child: FilledButton.icon(
        onPressed: () => Navigator.of(context).pop(true),
        icon: const Icon(Icons.check),
        label: const Text('اعتماد هذا التصميم'),
      ),
    )),
  );
}

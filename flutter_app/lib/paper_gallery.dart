import 'package:flutter/material.dart';

import 'paper_layout.dart';
import 'daily_sheet.dart';
import 'plans.dart';

class PaperThumbnail extends StatefulWidget {
  const PaperThumbnail({super.key, required this.paper});
  final PlanPaper paper;

  @override
  State<PaperThumbnail> createState() => _PaperThumbnailState();
}

class _PaperImage {
  _PaperImage(this.onChange);
  final VoidCallback onChange;
  ImageStream? stream;
  ImageInfo? frame;
  late final listener = ImageStreamListener((next, synchronous) {
    frame?.dispose();
    frame = next;
    if (!synchronous) onChange();
  });

  void resolve(ImageStream? next) {
    stream?.removeListener(listener);
    frame?.dispose();
    frame = null;
    stream = next;
    stream?.addListener(listener);
  }
}

class _PaperThumbnailState extends State<PaperThumbnail> {
  void refresh() {
    if (mounted) setState(() {});
  }

  late final artwork = _PaperImage(refresh);
  late final question = _PaperImage(refresh);

  void updateImages(PlanPaper? previous) {
    final paper = widget.paper;
    if (previous?.style != paper.style) {
      artwork.resolve(paper.style.fullWidth ? ornamentStream(paper.style) : null);
    }
    final asset = paper.figureAsset;
    if (asset != previous?.figureAsset) {
      question.resolve(asset == null ? null : figureStream(asset));
    }
  }

  @override
  void initState() {
    super.initState();
    updateImages(null);
  }

  @override
  void didUpdateWidget(PaperThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateImages(oldWidget.paper);
  }

  @override
  void dispose() {
    artwork.resolve(null);
    question.resolve(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: a4.width / a4.height,
    child: ClipRect(
      child: CustomPaint(painter: PaperPainter(widget.paper, artwork.frame?.image, question.frame?.image)),
    ),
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
      onTap: () =>
          Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => _ZoomPaper(paper: paper))),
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
    appBar: AppBar(title: Text(paper.title)),
    body: InteractiveViewer(
      maxScale: 4,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: PaperThumbnail(paper: paper),
        ),
      ),
    ),
  );
}

Widget stylePicker(
  BuildContext context,
  PaperStyle style,
  ValueChanged<PaperStyle> changed, {
  DailySheet? daily,
  AnnualPlan? annual,
  PaperMargins? margins,
}) {
  final scheme = Theme.of(context).colorScheme;
  return OutlinedButton(
    onPressed: () async {
      final result = await Navigator.of(context).push<PaperStyle>(
        MaterialPageRoute(
          builder: (_) => _Gallery(current: style, daily: daily, annual: annual, margins: margins),
        ),
      );
      if (result != null && context.mounted) changed(result);
    },
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 50),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      foregroundColor: scheme.onSurface,
    ),
    child: Row(
      children: [
        SizedBox(
          width: 31,
          height: 30,
          child: Stack(
            children: [
              for (var i = 0; i < 3; i++)
                PositionedDirectional(
                  start: i * 6.0,
                  top: 4,
                  child: Transform.rotate(
                    angle: (i - 1) * .26,
                    child: Container(
                      width: 15,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Color(style.colors[i]),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: scheme.surface, width: 1.2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Text('تصميم الورقة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            style.name,
            textAlign: TextAlign.end,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ),
        const SizedBox(width: 6),
        const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
      ],
    ),
  );
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.current, this.daily, this.annual, this.margins});
  final PaperStyle current;
  final DailySheet? daily;
  final AnnualPlan? annual;
  final PaperMargins? margins;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int filter = 0;
  final cache = <PaperStyle, PlanPaper>{};
  PlanPaper paper(PaperStyle s) => cache.putIfAbsent(s, () {
    if (widget.daily != null)
      return PaperLayout.daily(widget.daily!, paper: s, margins: widget.margins).first;
    if (widget.annual != null)
      return PaperLayout.annual(
        widget.annual!,
        s,
        margins: widget.margins ?? noPaperMargins,
        firstOnly: true,
      ).first;
    return PaperLayout.annualSample(s);
  });
  @override
  Widget build(BuildContext context) {
    final items = paperStyles
        .where(
          (s) => switch (filter) {
            1 => s.fullWidth,
            2 => s.motif.illustrated,
            3 => !s.fullWidth && !s.motif.illustrated && !s.id.startsWith('burgundy-'),
            4 => s.id.startsWith('burgundy-'),
            _ => true,
          },
        )
        .toList();
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.daily != null ? 'تصاميم الورقة اليومية' : 'تصاميم الورقة السنوية')),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 62,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final (i, label) in ['الكل', 'بعرض الورقة', 'زخارف', 'ملوّنة', 'عنّابية'].indexed)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 7),
                      child: ChoiceChip(
                        showCheckmark: false,
                        selected: filter == i,
                        selectedColor: colors.primary,
                        label: Text(
                          label,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: filter == i ? colors.onPrimary : null,
                          ),
                        ),
                        onSelected: (_) => setState(() => filter = i),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                key: ValueKey(filter),
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 22),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: (MediaQuery.sizeOf(context).width ~/ 192).clamp(2, 6),
                  childAspectRatio: .659,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 14,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final s = items[index], selected = widget.current == s;
                  // The grid uses small offline proofs. Lay out the user's actual lesson
                  // only in detail view, never while the grid is scrolling.
                  return Material(
                    clipBehavior: Clip.antiAlias,
                    color: selected ? colors.primaryContainer : colors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                      side: BorderSide(
                        color: selected ? colors.primary : colors.outlineVariant,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: InkWell(
                      onTap: () async {
                        final chosen = await Navigator.of(context).push<PaperStyle>(
                          MaterialPageRoute(
                            builder: (_) => _DesignDetail(styles: items, initial: index, paper: paper),
                          ),
                        );
                        if (context.mounted && chosen != null) Navigator.of(context).pop(chosen);
                      },
                      child: Stack(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 12, 10, 9),
                            child: Column(
                              children: [
                                Expanded(
                                  child: Center(
                                    child: AspectRatio(
                                      aspectRatio: a4.width / a4.height,
                                      child: Image.asset(
                                        s.thumbnail(widget.daily != null),
                                        filterQuality: FilterQuality.low,
                                        fit: BoxFit.contain,
                                        excludeFromSemantics: true,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    s.name,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: selected ? colors.onPrimaryContainer : colors.onSurface,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            PositionedDirectional(
                              top: 6,
                              start: 6,
                              child: CircleAvatar(
                                backgroundColor: colors.primary,
                                radius: 12,
                                child: Icon(Icons.check_rounded, color: colors.onPrimary, size: 18),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Artwork extends StatelessWidget {
  const _Artwork({required this.paper});
  final PlanPaper paper;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: Colors.white,
      boxShadow: [BoxShadow(color: Color(0x23203c6c), blurRadius: 9, offset: Offset(0, 3))],
    ),
    child: RepaintBoundary(child: PaperThumbnail(paper: paper)),
  );
}

class _DesignDetail extends StatefulWidget {
  const _DesignDetail({required this.styles, required this.initial, required this.paper});
  final List<PaperStyle> styles;
  final int initial;
  final PlanPaper Function(PaperStyle) paper;
  @override
  State<_DesignDetail> createState() => _DesignDetailState();
}

class _DesignDetailState extends State<_DesignDetail> {
  late int index = widget.initial;
  late final pages = PageController(initialPage: index);
  @override
  void dispose() {
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chosen = widget.styles[index];
    return Scaffold(
      appBar: AppBar(
        title: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(chosen.name, key: ValueKey(chosen.id)),
        ),
      ),
      body: PageView.builder(
        controller: pages,
        allowImplicitScrolling: true,
        itemCount: widget.styles.length,
        onPageChanged: (n) => setState(() => index = n),
        itemBuilder: (context, i) {
          final style = widget.styles[i];
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: GestureDetector(
                  onTap: () => Navigator.of(
                    context,
                  ).push<void>(MaterialPageRoute(builder: (_) => _ZoomPaper(paper: widget.paper(style)))),
                  child: _Artwork(paper: widget.paper(style)),
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: index == 0
                        ? null
                        : () => pages.previousPage(
                            duration: const Duration(milliseconds: 210),
                            curve: Curves.easeOut,
                          ),
                    tooltip: 'التصميم السابق',
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 16),
                  ),
                  Text('${number(index + 1)} من ${number(widget.styles.length)}'),
                  IconButton(
                    onPressed: index == widget.styles.length - 1
                        ? null
                        : () => pages.nextPage(
                            duration: const Duration(milliseconds: 210),
                            curve: Curves.easeOut,
                          ),
                    tooltip: 'التصميم التالي',
                    icon: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
                  ),
                ],
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, chosen),
                icon: const Icon(Icons.check_rounded),
                label: const Text('اعتماد هذا التصميم'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LivePaper extends StatefulWidget {
  const LivePaper({super.key, required this.papers, required this.open});
  final List<PlanPaper> papers;
  final VoidCallback open;
  @override
  State<LivePaper> createState() => _LivePaperState();
}

class _LivePaperState extends State<LivePaper> {
  int page = 0;
  final matrix = TransformationController();
  double scale = 1;
  void zoom(double n) {
    setState(() => scale = n.clamp(1.0, 3.5));
    matrix.value = Matrix4.diagonal3Values(scale, scale, 1);
  }

  @override
  void dispose() {
    matrix.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final count = widget.papers.length;
    if (page >= count) page = count - 1;
    final item = widget.papers[page];
    Widget button(IconData icon, String label, VoidCallback? handler) => IconButton(
      tooltip: label,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 35, height: 40),
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 18),
      onPressed: handler,
    );
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              children: [
                Icon(Icons.description_outlined, color: colors.primary, size: 19),
                const SizedBox(width: 5),
                const Expanded(
                  child: Text('معاينة الورقة', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                ),
                button(Icons.add, 'تكبير', scale >= 3.5 ? null : () => zoom(scale + .25)),
                InkWell(
                  onTap: () => zoom(1),
                  child: Text('${number((scale * 100).round())}٪', style: const TextStyle(fontSize: 13)),
                ),
                button(Icons.remove, 'تصغير', scale <= 1 ? null : () => zoom(scale - .25)),
                button(Icons.open_in_full_rounded, 'عرض موسّع', widget.open),
              ],
            ),
          ),
          ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: InteractiveViewer(
                transformationController: matrix,
                maxScale: 3.5,
                panEnabled: scale > 1,
                onInteractionEnd: (_) => setState(() => scale = matrix.value.getMaxScaleOnAxis()),
                child: GestureDetector(
                  onTap: widget.open,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    child: KeyedSubtree(
                      key: ValueKey((item.title, item.style.id, page)),
                      child: _Artwork(paper: item),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              button(
                Icons.arrow_back_ios_new_rounded,
                'الصفحة السابقة',
                page == 0
                    ? null
                    : () {
                        page--;
                        zoom(1);
                      },
              ),
              Text(
                'صفحة ${number(page + 1)} من ${number(count)}  ·  A4',
                style: const TextStyle(fontSize: 12),
              ),
              button(
                Icons.arrow_forward_ios_rounded,
                'الصفحة التالية',
                page == count - 1
                    ? null
                    : () {
                        page++;
                        zoom(1);
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

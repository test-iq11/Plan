import 'package:flutter/material.dart';
import 'plans.dart';
import 'paper_layout.dart';

final nightMode = ValueNotifier<bool>(false);
ThemeData plannerTheme(bool dark) {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xff295bea),
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: Color(dark ? 0xffa4bfff : 0xff2858df),
    onPrimary: dark ? const Color(0xff112142) : Colors.white,
    surface: Color(dark ? 0xff182338 : 0xffffffff),
    onSurface: Color(dark ? 0xfff7f9ff : 0xff172440),
    primaryContainer: Color(dark ? 0xff23395d : 0xffedf3ff),
    onPrimaryContainer: Color(dark ? 0xffb2ccff : 0xff214dc9),
    outlineVariant: Color(dark ? 0xff40516c : 0xffdbe3f0),
    onSurfaceVariant: Color(dark ? 0xffb2bfd5 : 0xff546780),
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(13));
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: scheme.outlineVariant),
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: 'NotoArabic',
    fontFamilyFallback: paperFontFallback,
    colorScheme: scheme,
    scaffoldBackgroundColor: Color(dark ? 0xff0e1627 : 0xfff4f6fb),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      border: border,
      enabledBorder: border,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'NotoArabic',
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: scheme.onSurface,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(44, 47), shape: shape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 46),
        shape: shape,
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    dividerColor: scheme.outlineVariant,
  );
}

class PlanBanner extends StatelessWidget {
  const PlanBanner({super.key, required this.grade, required this.annual});
  final int grade;
  final bool annual;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final w = bounds.maxWidth;
      return ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Container(
          height: (w * .29).clamp(98.0, 142.0),
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xff659cff), Color(0xff3167ee), Color(0xff244bd8)]),
          ),
          child: Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: _Grid())),
              Positioned(
                top: 5,
                bottom: 1,
                left: -3,
                width: w * .43,
                child: Image.asset('assets/planner.webp', fit: BoxFit.contain),
              ),
              Positioned(
                right: w * .05,
                top: 0,
                bottom: 0,
                width: w * .49,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 230),
                  child: Column(
                    key: ValueKey((annual, grade)),
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          annual ? 'الخطة السنوية' : 'الخطة اليومية',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: w > 440 ? 31 : 25,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'الرياضيات   •   ${gradeName(grade)}',
                          style: TextStyle(color: Colors.white, fontSize: w > 440 ? 14 : 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Grid extends CustomPainter {
  const _Grid();
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x20ffffff)
      ..strokeWidth = .7;
    c.save();
    c.rotate(-.22);
    for (double x = 0; x < w * .46; x += 22) {
      c.drawLine(Offset(x, 0), Offset(x, h * 2), p);
    }
    for (double y = 0; y < h * 2; y += 22) {
      c.drawLine(Offset(-h * .5, y), Offset(w * .45, y), p);
    }
    c.restore();
    for (final r in [.42, .48, .55, .63]) {
      c.drawCircle(
        Offset(w * 1.14, h * .82),
        r * w,
        p
          ..strokeWidth = w * .055
          ..color = const Color(0x0affffff),
      );
    }
    c.scale(w / 360, h / 106);
    p
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round;
    for (final (x, y, v) in [
      (15.0, 38.0, 0xffffd65a),
      (113.0, 12.0, 0xffd5e4ff),
      (129.0, 80.0, 0xff8befe2),
    ]) {
      c.save();
      c.translate(x, y);
      c.rotate(x < 30 ? -.26 : .53);
      p.color = Color(v);
      c.drawLine(const Offset(-4, 0), const Offset(4, 0), p);
      c.drawLine(const Offset(0, -4), const Offset(0, 4), p);
      c.restore();
    }
    c.drawPath(
      Path()
        ..moveTo(145, 30)
        ..lineTo(149, 35)
        ..lineTo(156, 24)
        ..lineTo(162, 24),
      p..color = const Color(0xffc5ddff),
    );
    c.drawCircle(const Offset(21, 85), 2.6, Paint()..color = const Color(0xff80e5e7));
  }

  @override
  bool shouldRepaint(_Grid oldDelegate) => false;
}

class PlanTab extends StatelessWidget {
  const PlanTab({
    super.key,
    required this.identifier,
    required this.label,
    required this.icon,
    required this.selected,
    required this.tap,
  });
  final String identifier;
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fg = selected ? colors.primary : colors.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        identifier: identifier,
        selected: selected,
        button: true,
        child: InkWell(
          onTap: tap,
          borderRadius: BorderRadius.circular(15),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            height: 52,
            decoration: BoxDecoration(
              color: selected ? colors.primaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: fg, size: 21),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 14, color: fg, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

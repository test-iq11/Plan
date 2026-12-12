import 'dart:math' as math;
import 'package:flutter/material.dart';

import 'plans.dart';

// Printed in A4 points. The two 125 pt wings leave the centre free for titles.
class Illustration {
  Illustration(this.style);
  final PaperStyle style;
  Color get base => Color(style.main);
  Color get deep => Color(style.deep);
  Color get ink => Color(style.accent);
  Color get tint => Color(style.fill);
  Color get mid => Color.lerp(base, Color(style.light), .47)!;

  void header(Canvas c, Size size) {
    c.save();
    c.clipRect(Offset.zero & size);
    c.scale(size.width / 596, size.height / 80);
    c.drawRect(
      const Rect.fromLTWH(0, 0, 596, 80),
      Paint()
        ..shader = LinearGradient(
          colors: [tint, Colors.white, Colors.white, tint],
          stops: const [0, .25, .75, 1],
        ).createShader(const Rect.fromLTWH(0, 0, 596, 80)),
    );
    for (final flip in [false, true]) {
      c.save();
      if (flip) {
        c.translate(596, 0);
        c.scale(-1, 1);
      }
      _wing(c, flip);
      c.restore();
    }
    c.restore();
  }

  void footer(Canvas c, double w, double h) {
    c.save();
    c.translate(0, h - 21);
    c.clipRect(Rect.fromLTWH(0, 0, w, 21));
    for (final side in [false, true]) {
      c.save();
      if (side) {
        c.translate(w, 0);
        c.scale(-1, 1);
      }
      c.scale(.69, .27);
      c.translate(0, 80);
      c.scale(1, -1);
      _wing(c, side);
      c.restore();
    }
    final pen = Paint()
      ..color = ink
      ..strokeWidth = .8;
    for (final d in [-1, 1]) {
      c.drawLine(Offset(w / 2 + d * 20, 11), Offset(w / 2 + d * 149, 11), pen);
      c.drawCircle(Offset(w / 2 + d * 18, 11), 1.9, pen);
    }
    c.restore();
  }

  void _wing(Canvas c, bool flip) {
    const pi = math.pi;
    final gold = const Color(0xffffbf54);
    final pale = const Color(0xfffff5d6);
    Paint fill(Color v) => Paint()..color = v;
    Paint line(Color v, double n) => Paint()
      ..color = v
      ..style = PaintingStyle.stroke
      ..strokeWidth = n
      ..strokeCap = StrokeCap.round;
    void dot(double x, double y, double r, Color v) => c.drawCircle(Offset(x, y), r, fill(v));
    void ring(double x, double y, double r, Color v, [double width = 1]) =>
        c.drawCircle(Offset(x, y), r, line(v, width));
    void stroke(Path p, Color v, [double width = 1]) => c.drawPath(p, line(v, width));
    void shape(Path p, Color v) => c.drawPath(p..close(), fill(v));
    void polygon(List<double> xy, Color v) =>
        shape(Path()..addPolygon([for (int i = 0; i < xy.length; i += 2) Offset(xy[i], xy[i + 1])], true), v);
    void star(double x, double y, double r, Color v, [int n = 4, double f = .35]) {
      final p = Path()..moveTo(x, y - r);
      for (int i = 1; i < n * 2; i++) {
        final a = i * pi / n - pi / 2, d = r * (i.isEven ? 1 : f);
        p.lineTo(x + math.cos(a) * d, y + math.sin(a) * d);
      }
      shape(p, v);
    }

    void petal(double x, double y, double angle, double l, double b, Color v) {
      c.save();
      c.translate(x, y);
      c.rotate(angle);
      shape(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(b, -l * .54, 0, -l)
          ..quadraticBezierTo(-b, -l * .54, 0, 0),
        v,
      );
      c.restore();
    }

    void flower(double x, double y, double r, int n, Color v) {
      for (int i = 0; i < n; i++) {
        c.save();
        c.translate(x, y);
        c.rotate(i * 2 * pi / n);
        c.drawOval(Rect.fromCenter(center: Offset(0, -r * .54), width: r * .67, height: r), fill(v));
        c.restore();
      }
      dot(x, y, r * .28, gold);
      dot(x, y, r * .12, deep);
    }

    void branch() {
      stroke(
        Path()
          ..moveTo(-7, 76)
          ..quadraticBezierTo(32, 21, 115, 4),
        deep,
        1.6,
      );
      for (var i = 0; i < 6; i++) {
        final t = (i + 1) / 8;
        final x = -7 + 78 * t + 44 * t * t, y = 76 - 110 * t + 38 * t * t;
        petal(x, y, t * .6 - .38, 29 - 12 * t, 12, i.isEven ? base : mid);
        petal(x, y, 1.68 + t * .8, 28 - 9 * t, 14, i.isEven ? ink : deep);
      }
    }

    switch (style.motif) {
      case Motif.tide:
        shape(
          Path()
            ..lineTo(172, 0)
            ..cubicTo(81, 8, 113, 52, 66, 42)
            ..cubicTo(27, 34, 36, 84, 0, 72),
          ink,
        );
        shape(
          Path()
            ..lineTo(138, 0)
            ..cubicTo(75, 6, 87, 48, 49, 32)
            ..quadraticBezierTo(14, 27, 0, 67),
          base,
        );
        shape(
          Path()
            ..lineTo(104, 0)
            ..cubicTo(55, 38, 39, -4, 0, 44),
          deep,
        );
        stroke(
          Path()
            ..moveTo(0, 52)
            ..cubicTo(28, -3, 63, 56, 105, 7),
          Colors.white,
          1.2,
        );
        for (final x in [63.0, 77.0, 91.0]) {
          ring(x, 65 - (x - 63) * .5, (x - 53) / 9, base, 1.2);
        }
      case Motif.jasmine:
        shape(
          Path()
            ..lineTo(135, 0)
            ..quadraticBezierTo(70, 50, 0, 62),
          deep,
        );
        branch();
        flower(25, 25, 21, 7, Colors.white);
        flower(62, 34, 16, 6, mid);
        flower(90, 14, 11, 5, pale);
        star(86, 56, 6, ink);
        dot(48, 59, 3, ink);
      case Motif.orbits:
        shape(
          Path()
            ..lineTo(166, 0)
            ..cubicTo(82, 2, 109, 78, 0, 80),
          deep,
        );
        c.save();
        c.translate(46, 35);
        c.rotate(-.4);
        c.drawCircle(
          Offset.zero,
          21,
          Paint()
            ..shader = LinearGradient(
              colors: [ink, const Color(0xffec766f), mid],
            ).createShader(const Rect.fromLTWH(-20, -20, 40, 40)),
        );
        c.drawOval(const Rect.fromLTWH(-36, -7, 72, 14), line(pale, 1.9));
        c.restore();
        star(88, 14, 8, Colors.white);
        star(12, 12, 4, ink);
        star(99, 48, 7, base);
        dot(20, 63, 2, mid);
        dot(74, 28, 1.6, Colors.white);
      case Motif.arabesque:
        polygon([0, 0, 132, 0, 66, 58, 44, 43, 0, 84], deep);
        for (final center in [const Offset(29, 29), const Offset(77, 13), const Offset(82, 55)]) {
          final r = center.dx == 29 ? 31.0 : 18.0;
          for (final k in [1.0, .87, .63, .47]) {
            star(center.dx, center.dy, k * r, k == 1 || k == .63 ? ink : base, 8, .7);
          }
          dot(center.dx, center.dy, 3, pale);
        }
      case Motif.peaks:
        dot(78, 27, 19, ink);
        polygon([0, 80, 0, 34, 27, 7, 69, 55, 87, 35, 126, 80], mid);
        polygon([0, 80, 39, 18, 81, 80], base);
        polygon([20, 48, 39, 18, 55, 42, 38, 35, 33, 42, 29, 37], Colors.white);
        polygon([0, 80, 0, 46, 42, 68, 65, 51, 108, 80], deep);
        for (int i = 0; i < 3; i++) {
          final x = i * 11.0 + 90;
          stroke(
            Path()
              ..moveTo(x, 11 + i * 4)
              ..relativeQuadraticBezierTo(3, -1, 5, 2)
              ..relativeQuadraticBezierTo(2, -4, 5, -4),
            deep,
            1,
          );
        }
      case Motif.olive:
        shape(
          Path()
            ..lineTo(93, 0)
            ..quadraticBezierTo(17, 9, 0, 71),
          tint,
        );
        branch();
        for (final v in [const Offset(16, 36), const Offset(53, 49), const Offset(87, 21)]) {
          dot(v.dx, v.dy, 5, deep);
          dot(v.dx + 1, v.dy - 1, 2, ink);
        }
      case Motif.fan:
        for (final center in [const Offset(95, -4), const Offset(23, 9), const Offset(0, 80)]) {
          for (int j = 0; j < 13; j++) {
            c.save();
            c.translate(center.dx, center.dy);
            c.rotate(pi * j / 13);
            c.drawOval(const Rect.fromLTWH(-6, -40, 12, 80), fill(j.isEven ? base : deep));
            c.drawOval(const Rect.fromLTWH(-6, -40, 12, 80), line(ink, .9));
            c.restore();
          }
          dot(center.dx, center.dy, 10, ink);
          dot(center.dx, center.dy, 6, deep);
        }
      case Motif.flights:
        for (final v in [const Offset(5, 15), const Offset(33, 7), const Offset(20, 20)]) {
          dot(v.dx, v.dy, 15, Colors.white);
        }
        final trail = Path()
          ..moveTo(0, 68)
          ..cubicTo(48, 25, 34, 81, 15, 54)
          ..quadraticBezierTo(3, 37, 58, 42);
        for (final m in trail.computeMetrics()) {
          for (double j = 0; j < m.length; j += 7) {
            stroke(m.extractPath(j, j + 3.5), base, 1.6);
          }
        }
        polygon([28, 29, 112, 10, 58, 50], base);
        polygon([58, 50, 61, 68, 112, 10], deep);
        polygon([61, 41, 112, 10, 90, 63], ink);
        polygon([28, 29, 112, 10, 51, 35], mid);
        star(92, 71, 5, gold);
      case Motif.rainbow:
        final colors = [base, ink, gold, const Color(0xff68c4ad), const Color(0xff699ae0)];
        for (int i = 0; i < 5; i++) {
          ring(10, 80, 81 - i * 11.0, colors[i], 9);
        }
        for (final v in [const Offset(60, 76), const Offset(80, 68), const Offset(99, 79)]) {
          dot(v.dx, v.dy, 16, Colors.white);
        }
        star(86, 16, 9, gold);
        star(108, 34, 5, base);
      case Motif.dunes:
        dot(62, 38, 25, ink);
        for (int j = 0; j < 3; j++) {
          c.save();
          c.translate(-15.0 * j, 10.0 * j);
          shape(
            Path()
              ..moveTo(0, 35)
              ..cubicTo(40, 9, 50, 68, 121, 41)
              ..quadraticBezierTo(110, 71, 130, 80)
              ..lineTo(0, 80),
            [mid, base, deep][j],
          );
          c.restore();
        }
        for (int i = 0; i < 4; i++) {
          stroke(
            Path()
              ..moveTo(79 + i * 6, 19 - i * 2)
              ..relativeLineTo(14, -4),
            base,
            1.3,
          );
        }
      case Motif.compass:
        c.save();
        c.rotate(-.2);
        for (double i = 0; i < 130; i += 8) {
          c.drawLine(Offset(i, 0), Offset(i, 100), line(mid.withValues(alpha: .55), .55));
          c.drawLine(Offset(0, i), Offset(111, i), line(mid.withValues(alpha: .55), .55));
        }
        c.restore();
        if (flip) {
          polygon([5, 63, 33, 4, 89, 64], base);
          polygon([23, 53, 36, 23, 65, 54], tint);
          for (int i = 0; i < 13; i++) {
            stroke(
              Path()
                ..moveTo(13 + i * 5, 63)
                ..relativeLineTo(0, i % 3 == 0 ? -6 : -3),
              Colors.white,
            );
          }
          ring(89, 17, 12, ink, 4);
        } else {
          ring(42, 51, 23, ink, 2);
          stroke(
            Path()
              ..moveTo(22, 71)
              ..lineTo(43, 15)
              ..lineTo(68, 68),
            deep,
            4,
          );
          dot(43, 15, 7, base);
          dot(43, 15, 3, gold);
          stroke(
            Path()
              ..moveTo(26, 40)
              ..quadraticBezierTo(46, 50, 64, 39),
            base,
            2,
          );
          star(93, 26, 8, ink);
        }
      case Motif.peacock:
        for (int i = 0; i < 5; i++) {
          c.save();
          c.translate(-4, 81);
          c.rotate(.13 + i * .34);
          for (final (j, v) in [deep, ink, base, gold, deep].indexed) {
            c.drawOval(
              Rect.fromCenter(center: const Offset(0, -56), width: 31 - j * 6.0, height: 51 - j * 9.0),
              fill(v),
            );
          }
          c.drawLine(Offset.zero, const Offset(0, -38), line(ink, 2));
          c.restore();
        }
      case Motif.sakura:
        stroke(
          Path()
            ..moveTo(0, 63)
            ..quadraticBezierTo(26, 6, 107, 10),
          deep,
          3,
        );
        stroke(
          Path()
            ..moveTo(31, 27)
            ..quadraticBezierTo(54, 47, 83, 46),
          base,
          1.6,
        );
        for (final v in [
          const Offset(17, 35),
          const Offset(45, 22),
          const Offset(74, 43),
          const Offset(96, 11),
        ]) {
          flower(v.dx, v.dy, 14, 5, ink);
          flower(v.dx, v.dy, 9, 5, base);
        }
        petal(95, 70, .58, 15, 8, ink);
        petal(40, 58, 1.96, 12, 7, mid);
      case Motif.aurora:
        shape(
          Path()
            ..lineTo(164, 0)
            ..quadraticBezierTo(77, 15, 0, 76),
          deep,
        );
        for (int i = 0; i < 20; i++) {
          final k = i / 20.0;
          stroke(
            Path()
              ..moveTo(0, 70 * k)
              ..cubicTo(32, 96 - 47 * k, 76, -42 + 88 * k, 128 - 24 * k, 0),
            Color.lerp(ink, base, k)!,
            2,
          );
        }
        star(45, 15, 7, Colors.white);
        star(82, 50, 6, base);
      case Motif.mosaic:
        for (int i = 0; i < 5; i++) {
          for (int j = 0; j < 4 - i * .6; j++) {
            c.save();
            c.translate(i * 22.0 + 10, j * 22.0 + 9);
            c.rotate((i + j % 2) * pi * .5);
            c.drawArc(
              const Rect.fromLTWH(-31, -31, 42, 42),
              0,
              pi * .5,
              true,
              fill([base, ink, deep, const Color(0xffec7261), mid][(i * 3 + j) % 5]),
            );
            c.restore();
          }
        }
      case Motif.lotus:
        for (int i = -3; i <= 3; i++) {
          final a = i * .46;
          petal(51, 73, a, 68 - 6 * i.abs().toDouble(), 28, i.isEven ? deep : base);
          petal(51, 73, a, 56 - 6 * i.abs().toDouble(), 17, ink);
          petal(51, 73, a, 45 - 6 * i.abs().toDouble(), 9, tint);
        }
        dot(51, 70, 6, gold);
        star(99, 20, 7, base);
      default:
        break;
    }
  }
}

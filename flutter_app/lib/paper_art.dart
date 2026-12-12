import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'plans.dart';
import 'illustrations.dart';

class PaperArt extends CustomPainter {
  const PaperArt(this.style);
  final PaperStyle style;

  static Future<Uint8List> render(PaperStyle style) async {
    final recorder = ui.PictureRecorder();
    const size = Size(960, 150);
    PaperArt(style).paint(Canvas(recorder), size);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        return bytes!.buffer.asUint8List();
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final pen = Paint()..isAntiAlias = true;
    void rect(double x, double y, double width, double height, int color) {
      canvas.drawRect(Rect.fromLTWH(w * x, h * y, w * width, h * height), pen..color = Color(color));
    }

    void poly(List<Offset> points, int color) {
      final path = Path()..addPolygon(points.map((p) => Offset(p.dx * w, p.dy * h)).toList(), true);
      canvas.drawPath(path, pen..color = Color(color));
    }

    void ellipse(double x, double y, double width, double height, int color) {
      canvas.drawOval(Rect.fromLTWH(w * x, h * y, w * width, h * height), pen..color = Color(color));
    }

    if (style.motif.illustrated) {
      Illustration(style).header(canvas, size);
      return;
    }
    rect(0, 0, 1, 1, style.main);
    switch (style.motif) {
      case Motif.facets:
        poly(const [Offset(0, 0), Offset(.66, 0), Offset(.41, 1), Offset(0, 1)], style.deep);
        poly(const [Offset(.58, 0), Offset(.74, 0), Offset(.85, 1), Offset(.39, 1)], style.accent);
        poly(const [Offset(.6, 0), Offset(.73, 0), Offset(.82, 1), Offset(.43, 1)], style.main);
      case Motif.frame:
        rect(.025, .12, .95, .76, style.accent);
        rect(.029, .15, .942, .70, style.deep);
        rect(.10, .43, .80, .14, style.main);
      case Motif.rail:
        rect(.78, 0, .22, 1, style.deep);
        rect(.78, 0, .012, 1, style.accent);
        rect(.84, .42, .10, .16, style.accent);
      case Motif.arch:
        ellipse(.22, -.62, .56, 2.22, style.accent);
        ellipse(.225, -.57, .55, 2.13, style.deep);
        ellipse(.29, -.43, .42, 1.85, style.main);
      case Motif.diamond:
        for (final center in [.18, .5, .82]) {
          poly([
            Offset(center, .12),
            Offset(center + .10, .50),
            Offset(center, .88),
            Offset(center - .10, .50),
          ], style.accent);
          poly([
            Offset(center, .20),
            Offset(center + .08, .50),
            Offset(center, .80),
            Offset(center - .08, .50),
          ], style.deep);
        }
      case Motif.bands:
        rect(0, .15, 1, .12, style.accent);
        rect(0, .35, 1, .30, style.deep);
        rect(0, .73, 1, .12, style.accent);
      case Motif.crest:
        final diameter = h * .89 / w;
        ellipse((1 - diameter) / 2, .055, diameter, .89, style.accent);
        ellipse((1 - diameter * .8) / 2, .145, diameter * .8, .71, style.deep);
        rect(.18, .48, .24, .04, style.accent);
        rect(.58, .48, .24, .04, style.accent);
      case Motif.formal:
        rect(0, 0, 1, .27, style.deep);
        rect(0, .73, 1, .27, style.deep);
        rect(.15, .27, .70, .035, style.accent);
        rect(.15, .695, .70, .035, style.accent);
      case Motif.diagonal:
        for (final x in [.05, .18, .31, .44, .57, .70, .83]) {
          poly([Offset(x, 0), Offset(x + .025, 0), Offset(x + .17, 1), Offset(x + .145, 1)], style.accent);
        }
      case Motif.wave:
        final wave = Path()
          ..moveTo(0, h * .56)
          ..cubicTo(w * .32, -h * .16, w * .61, h * 1.44, w, h * .32)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(wave, pen..color = Color(style.accent));
        final bottom = Path()
          ..moveTo(0, h * .66)
          ..cubicTo(w * .32, -h * .06, w * .61, h * 1.54, w, h * .41)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(bottom, pen..color = Color(style.deep));
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant PaperArt oldDelegate) => oldDelegate.style != style;
}

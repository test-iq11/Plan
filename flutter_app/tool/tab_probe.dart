import 'dart:io';

import 'package:image/image.dart' as img;

// The Pixel 6 emulator can return an empty Flutter accessibility tree during
// cold start. In that case, verify the actual two screens via the RTL tab bar.
// Return the other tab's tap position only for the expected selection.
void main(List<String> args) {
  if (args.length != 2 || !{'daily', 'annual'}.contains(args.last)) {
    throw ArgumentError('Expected a screenshot path and daily or annual');
  }
  final screen = img.decodePng(File(args.first).readAsBytesSync());
  if (screen == null || screen.width >= screen.height) exit(1);
  final w = screen.width, h = screen.height;
  final daily = args.last == 'daily';
  final left = daily ? w ~/ 2 : 0;
  final right = daily ? 0 : w ~/ 2;

  // Look for the selected pill (#edf3ff) on one side, absent on the other.
  // Require blue text/icon inside the same pill to reject a blank screen.
  bool background(img.Pixel p) =>
      (p.r - 237).abs() <= 4 && (p.g - 243).abs() <= 4 && p.b >= 251;
  bool foreground(img.Pixel p) => p.r < 100 && p.g < 150 && p.b > 175;
  int rows = 0, blue = 0;
  for (int y = h - 1; y > h * .82; y--) {
    int selected = 0, opposite = 0, ink = 0;
    for (int x = w ~/ 16; x < w * 7 ~/ 16; x += 2) {
      final pixel = screen.getPixel(left + x, y);
      if (background(pixel)) selected++;
      if (foreground(pixel)) ink++;
      if (background(screen.getPixel(right + x, y))) opposite++;
    }
    if (selected > w * .075 && opposite < w * .025) {
      rows++;
      blue += ink;
      if (rows >= w * .065 && blue >= w * .08) {
        stdout.writeln('${right + w ~/ 4} ${y + rows ~/ 4}');
        return;
      }
    } else if (rows > 0) {
      rows = 0;
      blue = 0;
    }
  }
  exit(1);
}

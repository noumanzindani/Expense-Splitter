// One-off: generates a simple placeholder app icon (three overlapping "coins"
// on an indigo field, evoking a shared/split bill). Run with:
//   dart run tool/gen_icon.dart
import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  const size = 1024;
  final image = img.Image(width: size, height: size);
  img.fill(image, color: img.ColorRgb8(0x3F, 0x51, 0xB5)); // indigo field

  final coins = <({int cx, int cy, img.ColorRgb8 color})>[
    (cx: 380, cy: 430, color: img.ColorRgb8(0xFF, 0xFF, 0xFF)),
    (cx: 644, cy: 430, color: img.ColorRgb8(0x80, 0xCB, 0xC4)),
    (cx: 512, cy: 650, color: img.ColorRgb8(0xFF, 0xD5, 0x4F)),
  ];
  for (final c in coins) {
    img.fillCircle(
      image,
      x: c.cx,
      y: c.cy,
      radius: 200,
      color: c.color,
      antialias: true,
    );
  }

  File('assets/icon/app_icon.png').writeAsBytesSync(img.encodePng(image));
  stdout.writeln('wrote assets/icon/app_icon.png');
}

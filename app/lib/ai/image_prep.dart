import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Resize to ≤ 1024 px on the long edge and re-encode as JPEG q80 with no EXIF (drops GPS and camera data).
Future<Uint8List> prepareImage(Uint8List raw) => Isolate.run(() {
      final src = img.decodeImage(raw);
      if (src == null) throw const FormatException('not an image');
      var out = img.bakeOrientation(src);
      final long = out.width > out.height ? out.width : out.height;
      if (long > 1024) {
        out = out.width >= out.height ? img.copyResize(out, width: 1024) : img.copyResize(out, height: 1024);
      }
      out.exif.clear();
      return img.encodeJpg(out, quality: 80);
    });

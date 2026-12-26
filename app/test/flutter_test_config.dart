import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// Goldens carry blurred shadows and the thali art, which rasterise slightly differently
/// on CI than on the VM (a few hundred pixels). Allow up to 0.5% difference.
class _Tolerant extends LocalFileComparator {
  _Tolerant(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final r = await GoldenFileComparator.compareLists(imageBytes, await getGoldenBytes(golden));
    return r.passed || r.diffPercent <= 0.005;
  }
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final c = goldenFileComparator;
  if (c is LocalFileComparator) goldenFileComparator = _Tolerant(Uri.parse('${c.basedir}x'));
  await testMain();
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tvc_core/tvc_core.dart';

import 'ui/app.dart';

Future<void> main() async {
  await bootstrapFirebase();
  runApp(const ProviderScope(child: PlateWiseApp()));
}

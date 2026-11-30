import 'dart:io';

import 'package:platewise/ui/intro_pages.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tvc_core/tvc_core.dart';

// Screenshots of the three onboarding pages (test/goldens/*.png). Regenerate with
//   flutter test --update-goldens test/onboarding_golden_test.dart
Future<void> _font(String family, String file) async {
  final bytes = await File('${Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter'}/bin/cache/artifacts/material_fonts/$file').readAsBytes();
  await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
}

void main() {
  setUpAll(() async {
    await _font('Roboto', 'Roboto-Regular.ttf');
    await _font('serif', 'Roboto-Regular.ttf'); // stands in for the device serif font
    await _font('MaterialIcons', 'MaterialIcons-Regular.otf');
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('onboarding pages', (t) async {
    t.view.physicalSize = const Size(1080, 1920);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: tvcTheme(const Color(0xFF2E7D5B)).copyWith(
        textTheme: Typography.material2021().black.apply(fontFamily: 'Roboto'),
        filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 16, fontWeight: FontWeight.w600))),
      ),
      home: const TvcOnboardingGate(pages: introPages, child: Scaffold(body: Text('HOME'))),
    ));
    await t.pumpAndSettle();
    for (var i = 1; i <= 3; i++) {
      await expectLater(find.byType(TvcOnboarding), matchesGoldenFile('goldens/onboarding_$i.png'));
      if (i < 3) {
        await t.tap(find.text('Next'));
        await t.pumpAndSettle();
      }
    }
    await t.tap(find.text('Get started'));
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });
}

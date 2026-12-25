// Legacy installs continue to draw the normal app in every appearance.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final mode in NexAppearanceMode.values) {
    if (mode == NexAppearanceMode.system) continue;
    testWidgets('${mode.name}: legacy glass choice draws normal Home', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final h = await NexTestHarness.create(onboarded: true);
      addTearDown(h.dispose);
      await h.preferences.setAppearanceMode(mode);
      await h.preferences.setLiquidGlass(true);
      await h.db.captureText('A note visible in the timeline');
      await h.db.captureText('Another line of the library, mid screen');
      await tester.pumpWidget(h.app());
      await tester.pumpAndSettle();
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.theme!.extension<NexVisualStyle>()!.liquidGlass, isFalse);
      expect(app.darkTheme!.extension<NexVisualStyle>()!.liquidGlass, isFalse);
      expect(find.byType(NexGlassBar), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}

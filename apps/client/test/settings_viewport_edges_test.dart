import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/screens/settings_sheet.dart';
import 'package:nex_ui/nex_ui.dart';

import 'support/nex_harness.dart';

Finder _clipOf(Finder child) => find.ancestor(
  of: child,
  matching: find.byWidgetPredicate(
    (widget) => widget is ClipRRect && widget.clipper != null,
  ),
);

void main() {
  testWidgets('Settings rounds the painted card at both scroll edges', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 580);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create(onboarded: false);
    addTearDown(h.dispose);
    final pixels = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: pixels,
        child: MaterialApp(
          theme: nexLightTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SettingsSheet(services: h.services, preferences: h.preferences),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final list = find.byKey(const ValueKey('settings-home'));
    final scroll = find.descendant(of: list, matching: find.byType(Scrollable));
    final position = tester.state<ScrollableState>(scroll).position;
    final search = find.byKey(const ValueKey('settings-search-surface'));
    final appBar = find.byType(NexAppBar);
    final originalTop = tester.getRect(appBar);
    final originalBottom = tester.getRect(search);
    final profile = _clipOf(
      find.byKey(const ValueKey('settings-profile-surface')),
    );

    RRect clip(Finder card) =>
        tester.widget<ClipRRect>(card).clipper!.getClip(tester.getSize(card));

    expect(clip(profile).tlRadiusX, 0);
    position.jumpTo(34);
    await tester.pumpAndSettle();
    final topCut = clip(profile);
    expect(topCut.top, greaterThan(0));
    expect(topCut.tlRadiusX, greaterThan(0));
    expect(topCut.trRadiusX, topCut.tlRadiusX);
    expect(topCut.blRadiusX, 0);

    final about = find.byKey(const ValueKey('settings-category-about'));
    await tester.scrollUntilVisible(about, 100, scrollable: scroll);
    await tester.pumpAndSettle();
    final aboutCard = _clipOf(about);
    final listRect = tester.getRect(list);
    final offset = position.pixels;
    final cardBefore = tester.getRect(aboutCard);
    position.jumpTo(offset + cardBefore.top - listRect.bottom + 27);
    await tester.pumpAndSettle();
    final bottomCut = clip(aboutCard);
    expect(bottomCut.top, 0);
    expect(bottomCut.height, closeTo(27, .01));
    expect(bottomCut.blRadiusX, 13.5);
    expect(bottomCut.brRadiusX, bottomCut.blRadiusX);
    expect(bottomCut.tlRadiusX, 0);
    expect(tester.getSize(aboutCard).height, cardBefore.height);
    expect(tester.getRect(appBar), originalTop);
    expect(tester.getRect(search), originalBottom);

    // Check the painted cut: both corner pixels are background, the middle
    // of the same line is still the card. A flat crop cannot pass this.
    final cardRect = tester.getRect(aboutCard);
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(pixels),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      try {
        final bytes = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        int at(double x, double y) =>
            bytes.getUint32((y.floor() * image.width + x.floor()) * 4);
        final y = listRect.bottom - 3;
        final background = at(cardRect.left - 4, y);
        expect(at(cardRect.left + 2, y), background);
        expect(at(cardRect.right - 3, y), background);
        expect(at(cardRect.center.dx, y), isNot(background));
      } finally {
        image.dispose();
      }
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('a category page clears the system strip and clips its card', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 520);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    final h = await NexTestHarness.create(onboarded: false);
    addTearDown(h.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: nexLightTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsSheet(services: h.services, preferences: h.preferences),
      ),
    );
    await tester.pumpAndSettle();
    final language = find.byKey(const ValueKey('settings-category-language'));
    await tester.scrollUntilVisible(
      language,
      120,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('settings-home')),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(language);
    await tester.pumpAndSettle();
    final list = tester.widget<ListView>(find.byType(ListView));
    final padding = list.padding! as EdgeInsets;
    expect(padding.bottom, greaterThanOrEqualTo(NexSpacing.lg + 24));
    expect(
      find.byWidgetPredicate(
        (widget) => widget is ClipRRect && widget.clipper != null,
      ),
      findsWidgets,
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nex_client/l10n/app_localizations.dart';
import 'package:nex_client/modules/smoke_free/sos_breathing.dart';
import 'package:nex_client/screens/pause/pause_art.dart';

const _art = ValueKey('sos-pause-breath-art');
const _count = ValueKey('sos-breath-count');
const _toggle = ValueKey('sos-breath-toggle');

Future<void> _pump(
  WidgetTester tester, {
  required String language,
  bool reduceMotion = false,
}) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(language),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduceMotion,
          textScaler: const TextScaler.linear(2),
        ),
        child: child!,
      ),
      home: const Scaffold(body: SingleChildScrollView(child: SosBreathing())),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Calm artwork is shared, but SOS keeps its own 4/6 cue', (
    tester,
  ) async {
    await _pump(tester, language: 'en');
    final art = find.byKey(_art);
    final toggle = find.byKey(_toggle);
    final count = find.byKey(_count);
    expect(tester.widget(art), isA<NexCalmBreathingArt>());
    expect(find.text('Start'), findsOneWidget);
    expect(count, findsNothing);
    expect(
      find.descendant(
        of: art,
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PauseArtPainter,
        ),
      ),
      findsOneWidget,
    );

    await tester.tap(toggle);
    await tester.pump();
    expect(find.text('Breathe in'), findsOneWidget);
    expect(tester.widget<Text>(count).data, '4');
    await tester.pump(const Duration(seconds: 2));
    expect(
      tester.widget<NexCalmBreathingArt>(art).progress,
      closeTo(0.5, 0.01),
    );
    await tester.pump(const Duration(seconds: 2, milliseconds: 10));
    expect(find.text('Breathe out'), findsOneWidget);
    expect(tester.widget<Text>(count).data, '6');
    await tester.pump(const Duration(seconds: 6));
    expect(find.text('Breathe in'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(count, findsNothing);
    expect(find.text('Start'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion keeps the drawing still with Persian counts', (
    tester,
  ) async {
    await _pump(tester, language: 'fa', reduceMotion: true);
    final art = find.byKey(_art);
    final toggle = find.byKey(_toggle);
    final count = find.byKey(_count);
    final still = tester.widget<NexCalmBreathingArt>(art).progress;
    await tester.tap(toggle);
    await tester.pump();
    expect(tester.widget<Text>(count).data, '۴');
    await tester.pump(const Duration(seconds: 4, milliseconds: 10));
    expect(tester.widget<Text>(count).data, '۶');
    expect(tester.widget<NexCalmBreathingArt>(art).progress, still);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}

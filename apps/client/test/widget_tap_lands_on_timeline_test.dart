import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'package:nex_client/app.dart';
import 'package:nex_client/platform/nex_preferences.dart';
import 'package:nex_client/platform/nex_services.dart';
import 'package:nex_client/platform/os_capture_bridge.dart';
import 'package:nex_client/screens/timeline_screen.dart';
import 'package:nex_client/widgets/capture_sheet.dart';
import 'package:nex_client/widgets/commitments_sheet.dart';
import 'package:nex_client/widgets/recurring_calendar.dart';

import 'support/nex_harness.dart';

class _WidgetCamera extends ImagePickerPlatform {
  ImageSource? requested;

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    requested = source;
    return null;
  }
}

/// Where a tap from outside the app lands.
///
/// The reported bug: open Settings, press home, tap a widget — and Nex comes
/// back to Settings. That is Android doing exactly the right thing for a
/// launch of a running task (resume it as it was left) and exactly the wrong
/// thing for a tap on a specific piece of the app, and neither half of the
/// app was in a position to notice. The intent carried no action, so Dart was
/// never told the tap had happened at all.
///
/// Every request from an OS surface now brings the timeline forward first.
/// These tests hold that for all four of them, because the failure is silent
/// in every one: the sheet a widget asks for opens *behind* whatever was on
/// screen, or nothing visible happens at all.
void main() {
  late NexTestHarness harness;
  late NexServices services;
  late NexPreferences preferences;
  late OsCaptureBridge bridge;

  setUp(() async {
    harness = await NexTestHarness.create(
      name: 'nex_widget_tap_',
      onboarded: true,
    );
    services = harness.services;
    preferences = harness.preferences;
    bridge = OsCaptureBridge(services);
  });

  tearDown(() async {
    bridge.dispose();
    await harness.dispose();
  });

  /// Brings the app up with something else stacked over the timeline.
  ///
  /// A plain route rather than the real Settings sheet: what is being tested
  /// is that *whatever* is on top goes away, and a route with a word in it
  /// says that without dragging a screen's worth of setup in behind it.
  Future<void> pumpWithARouteOnTop(WidgetTester tester) async {
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences, osCapture: bridge),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TimelineScreen), findsOneWidget);

    unawaited(
      Navigator.of(tester.element(find.byType(TimelineScreen))).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('somewhere else')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('somewhere else'), findsOneWidget);
  }

  testWidgets('a plain widget tap dismisses what was on top', (tester) async {
    await pumpWithARouteOnTop(tester);

    await bridge.handle({'type': 'open_timeline'});
    await tester.pumpAndSettle();

    expect(find.text('somewhere else'), findsNothing);
    expect(find.byType(TimelineScreen), findsOneWidget);
  });

  for (final (mode, kind) in const [
    ('text', CaptureKind.note),
    ('voice', CaptureKind.voice),
    ('checklist', CaptureKind.checklist),
  ]) {
    testWidgets('a $mode widget tap starts the requested capture', (
      tester,
    ) async {
      await pumpWithARouteOnTop(tester);
      await bridge.handle({'type': 'text_capture', 'mode': mode});
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.text('somewhere else'), findsNothing);
      final capture = tester.widget<CaptureSheet>(find.byType(CaptureSheet));
      expect(capture.initialKind, kind);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a photo widget tap invokes the camera route directly', (
    tester,
  ) async {
    final previous = ImagePickerPlatform.instance;
    final camera = _WidgetCamera();
    ImagePickerPlatform.instance = camera;
    addTearDown(() => ImagePickerPlatform.instance = previous);
    await pumpWithARouteOnTop(tester);
    await bridge.handle({'type': 'text_capture', 'mode': 'photo'});
    await tester.pumpAndSettle();

    expect(find.text('somewhere else'), findsNothing);
    expect(find.byType(CaptureSheet), findsNothing);
    expect(camera.requested, ImageSource.camera);
  });

  testWidgets('a recap refresh brings the card it spins into view', (
    tester,
  ) async {
    await pumpWithARouteOnTop(tester);

    await bridge.handle({'type': 'refresh_recap'});
    await tester.pumpAndSettle();

    expect(find.text('somewhere else'), findsNothing);
    expect(find.byType(TimelineScreen), findsOneWidget);
  });

  testWidgets('a warm Plan header tap goes straight to today', (tester) async {
    await pumpWithARouteOnTop(tester);

    await bridge.handle({'type': 'open_plan'});
    await tester.pumpAndSettle();

    expect(find.text('somewhere else'), findsNothing);
    expect(
      tester.widget<RecurringScreen>(find.byType(RecurringScreen)).asPlan,
      isTrue,
    );
    expect(find.byType(RecurringCalendar), findsOneWidget);
    final today = tester.widget<IconButton>(
      find.byKey(const ValueKey('plan-jump-today')),
    );
    expect(today.onPressed, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('nothing is dismissed when the timeline is already showing', (
    tester,
  ) async {
    // The ordinary case, and the one a blunt `popUntil` would get wrong in a
    // way nobody would notice until it ate something: with nothing stacked
    // over the timeline there is nothing to pop, and the guard is what says
    // so.
    await tester.pumpWidget(
      NexApp(services: services, preferences: preferences, osCapture: bridge),
    );
    await tester.pumpAndSettle();

    await bridge.handle({'type': 'open_timeline'});
    await tester.pumpAndSettle();

    expect(find.byType(TimelineScreen), findsOneWidget);
  });
}
